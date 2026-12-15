# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class PolicyTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues

  P = FriendlyRecurringTasks::Policy

  def test_editor_can_edit_existing_issue
    user = member_with(%i[edit_issues], 'frt_editor')
    assert P.editable?(Issue.find(1), user)
  end

  def test_own_issues_editor_only_for_own_issue
    user = member_with(%i[edit_own_issues], 'frt_own')
    own = Issue.generate!(project_id: 1, tracker_id: 1, author: user, status_id: 1, subject: 'mine')
    assert P.editable?(own, user)
    assert_not P.editable?(Issue.find(1), user)
  end

  def test_adder_can_set_rule_on_new_issue_but_not_edit_existing
    user = member_with(%i[add_issues], 'frt_adder')
    fresh = Issue.new(project: Project.find(1), tracker: Tracker.find(1))
    assert P.editable?(fresh, user)
    assert_not P.editable?(Issue.find(1), user)
  end

  def test_just_created_issue_uses_creation_policy
    user = member_with(%i[add_issues], 'frt_adder2')
    issue = Issue.new(project: Project.find(1), tracker: Tracker.find(1), author: user, subject: 'new', status_id: 1)
    issue.save!
    assert issue.saved_change_to_id?
    assert P.editable?(issue, user)
  end

  def test_disabled_plugin_or_inactive_project_blocks
    user = member_with(%i[edit_issues], 'frt_editor2')
    with_frt_settings('enabled' => '0') { assert_not P.editable?(Issue.find(1), user) }
    Project.find(1).update_column(:status, Project::STATUS_ARCHIVED)
    assert_not P.editable?(Issue.find(1).reload, user)
  end

  def test_visible_follows_issue_visibility
    user = member_with(%i[edit_issues], 'frt_viewer')
    assert P.visible?(Issue.find(1), user)
    with_frt_settings('enabled' => '0') { assert_not P.visible?(Issue.find(1), user) }
  end
end
