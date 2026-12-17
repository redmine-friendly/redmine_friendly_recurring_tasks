# frozen_string_literal: true

Redmine::Plugin.register :redmine_friendly_recurring_tasks do
  name 'Redmine Friendly Recurring Tasks'
  author 'Michael Kalus'
  description 'Repeat an issue: when it is closed, the next occurrence is created automatically.'
  version '0.2.1'
  url 'https://github.com/redmine-friendly/redmine_friendly_recurring_tasks'
  author_url 'https://michaelkalus.cz'
  requires_redmine version_or_higher: '6.0'

  settings default: { 'enabled' => '1' }, partial: 'settings/friendly_recurring_tasks'
end

FriendlyRecurringTasks::Hooks
Issue.prepend(FriendlyRecurringTasks::IssuePatch) unless Issue.ancestors.include?(FriendlyRecurringTasks::IssuePatch)
