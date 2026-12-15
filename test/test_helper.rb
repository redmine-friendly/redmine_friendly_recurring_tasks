# frozen_string_literal: true

require File.expand_path(File.dirname(__FILE__) + '/../../../test/test_helper')

module FriendlyRecurringTasksTestHelper
  def member_with(perms, login, project: Project.find(1))
    role = Role.generate!(permissions: [:view_issues] + perms, assignable: true)
    user = User.generate! do |u|
      u.login = login
      u.password = 'frt12345'
      u.password_confirmation = 'frt12345'
      u.must_change_passwd = false
    end
    Member.create!(principal: user, project: project, roles: [role])
    user.reload
  end

  def with_frt_settings(overrides, &block)
    base = Redmine::Plugin.find(:redmine_friendly_recurring_tasks).settings[:default]
    with_settings(plugin_redmine_friendly_recurring_tasks: base.merge(overrides), &block)
  end

  def close_status
    IssueStatus.find(5)
  end

  def open_status
    IssueStatus.find(1)
  end

  # Issue in project 1, tracker 1 (default status 1), author jsmith (2).
  def recurring_issue(mode: 'weekly', every: 1, unit: 'weeks', start_date: Date.new(2026, 10, 5), due_date: Date.new(2026, 10, 12), **attrs)
    issue = Issue.generate!({ project_id: 1, tracker_id: 1, author_id: 2, status_id: 1,
                              subject: 'Recurring', start_date: start_date, due_date: due_date }.merge(attrs))
    FriendlyRecurrence.create!(issue: issue, mode: mode, every: every, unit: unit,
                               anchor_date: due_date || start_date || Date.today, author_id: 2)
    issue.reload
  end
end

ActiveSupport::TestCase.include FriendlyRecurringTasksTestHelper
Redmine::IntegrationTest.include FriendlyRecurringTasksTestHelper
