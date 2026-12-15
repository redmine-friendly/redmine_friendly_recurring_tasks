# frozen_string_literal: true

module FriendlyRecurringTasks
  class Hooks < Redmine::Hook::ViewListener
    def view_issues_form_details_bottom(context = {})
      issue = context[:issue]
      return '' unless issue && Policy.editable?(issue, User.current)

      rule = issue.new_record? ? nil : FriendlyRecurrence.find_by(issue_id: issue.id)
      context[:hook_caller].render(partial: 'friendly_recurrences/form', locals: { rule: rule })
    end

    def controller_issues_new_before_save(context = {})
      stage(context)
    end

    def controller_issues_edit_before_save(context = {})
      stage(context)
    end

    def view_issues_edit_notes_bottom(context = {})
      issue = context[:issue]
      user = User.current
      return '' unless issue&.persisted? && Policy.visible?(issue, user)

      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      return '' unless rule

      context[:hook_caller].render(partial: 'friendly_recurrences/close_notice', locals: {
        rule: rule,
        preview: Generator.next_date_preview(issue, user),
        already_closed: issue.closed?,
        stop_checked: context[:controller].params.dig(PARAM_KEY, :stop).to_s == '1',
        closed_ids: IssueStatus.where(is_closed: true).order(:id).pluck(:id),
        terminating_ids: FriendlyRecurringTasks.terminating_status_ids.sort,
        can_stop: Policy.editable?(issue, user)
      })
    end

    def view_issues_show_details_bottom(context = {})
      issue = context[:issue]
      user = User.current
      return '' unless issue && Policy.visible?(issue, user)

      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      next_issue = FriendlyRecurrenceOccurrence.find_by(source_issue_id: issue.id)&.generated_issue
      previous_issue = FriendlyRecurrenceOccurrence.find_by(generated_issue_id: issue.id)&.source_issue
      next_issue = nil unless next_issue&.visible?(user)
      previous_issue = nil unless previous_issue&.visible?(user)
      return '' if rule.nil? && next_issue.nil? && previous_issue.nil?

      context[:hook_caller].render(partial: 'friendly_recurrences/details',
                                   locals: { rule: rule, next_issue: next_issue, previous_issue: previous_issue,
                                             can_stop: rule && Policy.editable?(issue, user) })
    end

    private

    def stage(context)
      RuleWriter.stage(context[:issue], context[:params]) if FriendlyRecurringTasks.enabled?
      ''
    end
  end
end
