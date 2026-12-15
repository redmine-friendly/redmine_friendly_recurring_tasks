# frozen_string_literal: true

module FriendlyRecurringTasks
  module Policy
    module_function

    def editable?(issue, user)
      return false unless FriendlyRecurringTasks.enabled?

      project = issue.project
      return false unless project&.active?

      if issue.new_record? || issue.saved_change_to_id?
        user.allowed_to?(:add_issues, project) && project.trackers.include?(issue.tracker)
      else
        issue.attributes_editable?(user)
      end
    end

    def visible?(issue, user)
      FriendlyRecurringTasks.enabled? && issue.visible?(user)
    end
  end
end
