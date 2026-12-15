# frozen_string_literal: true

module FriendlyRecurringTasks
  module RuleWriter
    module_function

    def stage(issue, params)
      raw = params[PARAM_KEY]
      raw = params[PARAM_KEY.to_s] if raw.nil?
      return unless raw.is_a?(Hash) || raw.is_a?(ActionController::Parameters)

      raw = indifferent(raw)
      issue.frt_rule_params = { 'mode' => raw[:mode].to_s, 'every' => raw[:every].to_s, 'unit' => raw[:unit].to_s,
                                'stop' => raw[:stop].to_s }
    end

    def apply(issue, rule_params, user)
      return unless FriendlyRecurringTasks.enabled?
      return unless Policy.editable?(issue, user)

      mode = rule_params['mode'].to_s
      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      stop = TRUE_VALUES.include?(rule_params['stop'])
      return if mode.blank? && !stop

      if stop
        stop(issue, user)
        return
      end
      if mode == NONE
        rule&.destroy
        issue.association(:friendly_recurrence).reset
        return
      end
      return unless MODES.include?(mode)

      rule ||= FriendlyRecurrence.new(issue: issue)
      rule.mode = mode
      if mode == 'custom'
        rule.every = rule_params['every'].to_i.clamp(1, 999)
        rule.unit = UNITS.include?(rule_params['unit']) ? rule_params['unit'] : 'days'
      end
      if rule.rule_changed?
        rule.author = user
        rule.anchor_date = anchor_for(issue)
      end
      FriendlyRecurrence.transaction(requires_new: true) { rule.save! }
      issue.association(:friendly_recurrence).reset
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid, ActiveRecord::StaleObjectError => e
      Rails.logger.warn("[friendly_recurring_tasks] rule for ##{issue.id} not saved: #{e.class}: #{e.message}")
      issue.association(:friendly_recurrence).reset
    end

    # Ends the recurrence by the user's choice; a journal note records it.
    def stop(issue, user)
      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      issue.association(:friendly_recurrence).reset
      return false unless rule

      rule.destroy
      Journal.new(journalized: issue, user: user, notes: FriendlyRecurringTasks.t(:frt_journal_stopped)).save
      true
    end

    def reanchor(issue)
      rule = FriendlyRecurrence.find_by(issue_id: issue.id)
      return unless rule

      date =
        if issue.saved_change_to_due_date? && issue.due_date_before_last_save.nil? && issue.due_date
          issue.due_date
        elsif issue.due_date.nil? && issue.saved_change_to_start_date? && issue.start_date_before_last_save.nil? && issue.start_date
          issue.start_date
        end
      return unless date && date != rule.anchor_date

      rule.update_column(:anchor_date, date)
      issue.association(:friendly_recurrence).reset
    end

    def indifferent(value)
      hash = value.respond_to?(:to_unsafe_h) ? value.to_unsafe_h : value.to_h
      hash.with_indifferent_access
    end

    def anchor_for(issue)
      issue.due_date || issue.start_date || User.current.today
    end
  end
end
