# frozen_string_literal: true

module FriendlyRecurringTasks
  class Generator
    class Failed < StandardError; end

    MAX_ERROR = 255

    def self.call(source, user)
      new(source, user).call
    end

    # [date, :due] or [date, :start]: what the next occurrence would get if the
    # issue were closed today; nil when the rule cannot be evaluated.
    def self.next_date_preview(issue, user)
      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      return if rule.nil?

      start_date, due_date = Schedule.next_dates(
        start_date: issue.start_date, due_date: issue.due_date,
        anchor: rule.anchor_date, mode: rule.mode, every: rule.every, unit: rule.unit,
        today: user.today
      )
      due_date ? [due_date, :due] : [start_date, :start]
    rescue ArgumentError
      nil
    end

    def initialize(source, user)
      @source = Issue.find(source.id)
      @user = user
    end

    def call
      rule = FriendlyRecurrence.find_by(issue_id: @source.id)
      return if rule.nil?
      return terminate(rule) if FriendlyRecurringTasks.terminating_status?(@source.status)
      return if FriendlyRecurrenceOccurrence.exists?(source_issue_id: @source.id)

      generated = nil
      begin
        Issue.transaction(requires_new: true) do
          check_preconditions!
          generated = build_next(rule)
          generated.save!
          FriendlyRecurrenceOccurrence.create!(source_issue: @source, generated_issue: generated)
          rule.update!(issue: generated, last_error: nil)
        end
      rescue ActiveRecord::RecordNotUnique => e
        return nil if FriendlyRecurrenceOccurrence.exists?(source_issue_id: @source.id)

        record_failure(rule, e)
        return nil
      rescue StandardError => e
        record_failure(rule, e)
        return nil
      end
      add_note(FriendlyRecurringTasks.t(:frt_journal_next, id: generated.id))
      generated
    end

    private

    def terminate(rule)
      rule.destroy
      add_note(FriendlyRecurringTasks.t(:frt_journal_terminated, status: @source.status.name))
      nil
    end

    def check_preconditions!
      project = @source.project
      unless project&.active? && project.module_enabled?(:issue_tracking)
        raise Failed, FriendlyRecurringTasks.t(:frt_error_project_inactive)
      end
      raise Failed, FriendlyRecurringTasks.t(:frt_error_tracker_disabled) unless project.trackers.include?(@source.tracker)

      status = @source.default_status
      raise Failed, FriendlyRecurringTasks.t(:frt_error_no_default_status) if status.nil? || status.is_closed?
    end

    def build_next(rule)
      issue = Issue.new
      issue.copy_from(@source, attachments: false, subtasks: false, link: true)
      issue.status = @source.default_status
      issue.author = @source.author
      issue.done_ratio = 0
      issue.closed_on = nil
      parent = @source.parent
      issue.parent_issue_id = parent.id if parent && !parent.closed?
      version = @source.fixed_version
      issue.fixed_version_id = nil unless version && version.status == 'open'
      assignee = @source.assigned_to
      issue.assigned_to_id = nil unless assignee && issue.assignable_users.include?(assignee)
      start_date, due_date = Schedule.next_dates(
        start_date: @source.start_date, due_date: @source.due_date,
        anchor: rule.anchor_date, mode: rule.mode, every: rule.every, unit: rule.unit,
        today: @user.today
      )
      issue.start_date = start_date
      issue.due_date = due_date
      issue
    end

    def record_failure(rule, error)
      message =
        case error
        when Failed then error.message
        when ActiveRecord::RecordInvalid then error.record.errors.full_messages.join(', ')
        else FriendlyRecurringTasks.t(:frt_error_unexpected)
        end
      message = message.to_s.truncate(MAX_ERROR)
      Rails.logger.error("[friendly_recurring_tasks] issue ##{@source.id}: #{error.class}: #{error.message}\n#{Array(error.backtrace).first(10).join("\n")}")
      rule.update_column(:last_error, message)
      add_note(FriendlyRecurringTasks.t(:frt_journal_failed, error: message))
    end

    def add_note(text)
      journal = Journal.new(journalized: @source, user: @user, notes: text)
      journal.save
    end
  end
end
