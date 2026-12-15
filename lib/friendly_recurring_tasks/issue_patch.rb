# frozen_string_literal: true

module FriendlyRecurringTasks
  module IssuePatch
    def self.prepended(base)
      base.has_one :friendly_recurrence, class_name: 'FriendlyRecurrence', dependent: :destroy, inverse_of: :issue
      base.has_one :friendly_recurrence_as_source, class_name: 'FriendlyRecurrenceOccurrence',
                                                   foreign_key: :source_issue_id, dependent: :destroy
      base.has_one :friendly_recurrence_as_generated, class_name: 'FriendlyRecurrenceOccurrence',
                                                      foreign_key: :generated_issue_id, dependent: :destroy
      base.before_save :frt_remember_closing
      base.after_save :frt_write_rule
      base.after_rollback :frt_reset_closing
      base.after_commit :frt_generate_next, on: %i[create update]
    end

    attr_accessor :frt_rule_params

    private

    def frt_remember_closing
      @frt_closing ||= closing?
      true
    end

    def frt_reset_closing
      @frt_closing = false
    end

    def frt_write_rule
      params = frt_rule_params
      unless params.nil?
        self.frt_rule_params = nil
        FriendlyRecurringTasks::RuleWriter.apply(self, params, User.current)
      end
      FriendlyRecurringTasks::RuleWriter.reanchor(self)
    end

    def frt_generate_next
      return unless @frt_closing

      @frt_closing = false
      return unless closed?
      return unless FriendlyRecurringTasks.enabled?
      return unless FriendlyRecurrence.exists?(issue_id: id)

      FriendlyRecurringTasks::Generator.call(self, User.current)
    rescue StandardError => e
      Rails.logger.error("[friendly_recurring_tasks] generation for ##{id} raised #{e.class}: #{e.message}")
      nil
    end
  end
end
