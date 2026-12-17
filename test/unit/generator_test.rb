# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class GeneratorTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues, :issue_categories, :versions, :workflows

  def setup
    @closer = member_with(%i[edit_issues add_issues], 'frt_closer')
    User.current = @closer
    travel_to Time.zone.local(2026, 10, 14, 9, 0, 0)
  end

  def teardown
    travel_back
    User.current = nil
  end

  def close!(issue)
    issue.init_journal(@closer, 'done')
    issue.status = close_status
    assert issue.save, issue.errors.full_messages.join(', ')
    issue
  end

  def generated_for(issue)
    FriendlyRecurrenceOccurrence.find_by(source_issue_id: issue.id)&.generated_issue
  end

  def test_closing_creates_next_occurrence_with_shifted_dates
    issue = recurring_issue(assigned_to_id: 3, category_id: 1, estimated_hours: 2.5, is_private: true)
    assert_difference 'Issue.count', 1 do
      close!(issue)
    end
    nxt = generated_for(issue)
    assert_equal 'Recurring', nxt.subject
    assert_equal open_status, nxt.status
    assert_equal User.find(2), nxt.author
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 19)], [nxt.start_date, nxt.due_date]
    assert_equal 0, nxt.done_ratio
    assert_equal [3, 1, 2.5, true], [nxt.assigned_to_id, nxt.category_id, nxt.estimated_hours, nxt.is_private]
    assert_nil nxt.closed_on
    assert_equal nxt, FriendlyRecurrence.find_by!(mode: 'weekly').issue
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert nxt.relations_to.any? { |r| r.relation_type == IssueRelation::TYPE_COPIED_TO && r.issue_from_id == issue.id }
  end

  def test_closing_writes_separate_journal_note_and_keeps_user_note
    issue = recurring_issue
    close!(issue)
    nxt = generated_for(issue)
    notes = issue.reload.journals.order(:id).map(&:notes)
    assert_includes notes, 'done'
    assert_includes notes, FriendlyRecurringTasks.t(:frt_journal_next, id: nxt.id)
    assert_equal 2, notes.size
  end

  def test_closing_without_rule_does_nothing
    issue = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'plain')
    assert_no_difference 'Issue.count' do
      close!(issue)
    end
  end

  def test_status_change_between_open_statuses_does_nothing
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      issue.init_journal(@closer)
      issue.status = IssueStatus.find(2)
      assert issue.save
    end
  end

  def test_reopen_and_close_after_success_does_nothing
    issue = recurring_issue
    close!(issue)
    assert_no_difference 'Issue.count' do
      issue.reload.init_journal(@closer)
      issue.status = open_status
      assert issue.save
      close!(issue)
    end
  end

  def test_issue_created_directly_closed_generates_once
    assert_difference 'Issue.count', 2 do
      issue = Issue.new(project_id: 1, tracker_id: 1, author_id: 2, subject: 'logged', due_date: Date.new(2026, 10, 12))
      issue.status = close_status
      issue.frt_rule_params = { 'mode' => 'weekly' }
      assert issue.save, issue.errors.full_messages.join(', ')
      assert_equal Date.new(2026, 10, 19), generated_for(issue).due_date
    end
  end

  def test_disabled_plugin_generates_nothing_and_keeps_rule
    issue = recurring_issue
    with_frt_settings('enabled' => '0') do
      assert_no_difference 'Issue.count' do
        close!(issue)
      end
    end
    assert_equal issue, FriendlyRecurrence.find_by!(mode: 'weekly').issue
  end

  def test_closed_default_status_fails_softly
    Tracker.find(1).update_column(:default_status_id, close_status.id)
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      close!(issue)
    end
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_equal FriendlyRecurringTasks.t(:frt_error_no_default_status), rule.last_error
    assert issue.reload.closed?
    assert_includes issue.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_failed, error: rule.last_error)
    assert_nil FriendlyRecurrenceOccurrence.find_by(source_issue_id: issue.id)
  end

  def test_retry_after_failure_works_on_reopen_and_close
    Tracker.find(1).update_column(:default_status_id, close_status.id)
    issue = recurring_issue
    close!(issue)
    Tracker.find(1).update_column(:default_status_id, open_status.id)
    issue.reload.init_journal(@closer)
    issue.status = open_status
    assert issue.save
    assert_difference 'Issue.count', 1 do
      close!(issue.reload)
    end
    assert_nil FriendlyRecurrence.find_by!(mode: 'weekly').last_error
  end

  def test_precondition_failure_rolls_back_without_orphan
    issue = recurring_issue
    # The project loses tracker 1 after the rule was set. Closing the old issue still
    # passes (core checks tracker inclusion only when tracker or project change).
    Project.find(1).trackers = Project.find(1).trackers.reject { |t| t.id == 1 }
    assert_no_difference ['Issue.count', 'FriendlyRecurrenceOccurrence.count'] do
      close!(issue.reload)
    end
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_equal FriendlyRecurringTasks.t(:frt_error_tracker_disabled), rule.last_error
    assert issue.reload.closed?
    assert_includes issue.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_failed, error: rule.last_error)
  end

  def test_core_validation_failure_is_reported_with_message
    issue = recurring_issue
    # Required-field rules apply to new records by AUTHOR role (jsmith = Manager, role 1)
    # for the copy's status (New). The old issue is validated for status Closed, where
    # no rule exists, so closing it passes while the copy fails on the blank category.
    WorkflowPermission.create!(tracker_id: 1, old_status_id: open_status.id, role_id: 1,
                               field_name: 'category_id', rule: 'required')
    assert_no_difference ['Issue.count', 'FriendlyRecurrenceOccurrence.count'] do
      close!(issue.reload)
    end
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_match(/Category/i, rule.last_error)
    assert issue.reload.closed?
    assert_includes issue.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_failed, error: rule.last_error)
  end

  def test_closed_parent_yields_top_level_occurrence
    parent = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'parent')
    child = recurring_issue(parent_issue_id: parent.id)
    close!(child)
    nxt = generated_for(child)
    assert_equal parent.id, nxt.parent_id
    close!(parent.reload)
    close!(nxt.reload)
    assert_nil generated_for(nxt).parent_id
  end

  def test_closed_version_and_unassignable_assignee_are_cleared
    version = Version.generate!(project: Project.find(1), status: 'open')
    outsider = User.generate!
    issue = recurring_issue(fixed_version_id: version.id)
    issue.update_columns(assigned_to_id: outsider.id)
    version.update_column(:status, 'closed')
    close!(issue.reload)
    nxt = generated_for(issue)
    assert_nil nxt.fixed_version_id
    assert_nil nxt.assigned_to_id
  end

  def test_done_ratio_from_status_setting
    with_settings(issue_done_ratio: 'issue_status') do
      open_status.update_column(:default_done_ratio, 10)
      issue = recurring_issue
      close!(issue)
      assert_equal 10, generated_for(issue).done_ratio
    end
  end

  def test_concurrent_second_run_is_noop
    issue = recurring_issue
    close!(issue)
    assert_no_difference 'Issue.count' do
      assert_nil FriendlyRecurringTasks::Generator.call(issue.reload, @closer)
    end
  end

  def test_checklist_is_copied_unticked_when_closer_may_edit_checklists
    skip 'redmine_friendly_checklists not installed' unless Redmine::Plugin.installed?(:redmine_friendly_checklists)
    issue = recurring_issue
    issue.friendly_checklist_items.create!(subject: 'step', position: 1, is_done: true)
    role = @closer.roles_for_project(Project.find(1)).first
    role.add_permission!(:view_friendly_checklists, :edit_friendly_checklists)
    close!(issue.reload)
    items = generated_for(issue).friendly_checklist_items.to_a
    assert_equal ['step'], items.map(&:subject)
    assert items.none?(&:is_done)
  end

  def test_checklist_is_not_copied_without_checklist_permission
    skip 'redmine_friendly_checklists not installed' unless Redmine::Plugin.installed?(:redmine_friendly_checklists)
    issue = recurring_issue
    issue.friendly_checklist_items.create!(subject: 'step', position: 1, is_done: true)
    assert_difference 'Issue.count', 1 do
      close!(issue.reload)
    end
    assert_empty generated_for(issue).friendly_checklist_items.to_a
  end

  def test_unique_violation_without_existing_occurrence_is_recorded
    issue = recurring_issue
    FriendlyRecurrenceOccurrence.stubs(:create!).raises(ActiveRecord::RecordNotUnique, 'dup')
    assert_no_difference 'Issue.count' do
      close!(issue)
    end
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_equal FriendlyRecurringTasks.t(:frt_error_unexpected), rule.last_error
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_failed, error: rule.last_error)
  end

  def test_terminating_status_ends_recurrence_without_generation
    issue = recurring_issue
    issue.init_journal(@closer)
    issue.status = IssueStatus.find(6)
    assert_no_difference ['Issue.count', 'FriendlyRecurrenceOccurrence.count'] do
      assert issue.save
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_terminated, status: 'Rejected')
  end

  def test_next_date_preview_matches_generation
    issue = recurring_issue
    assert_equal [Date.new(2026, 10, 19), :due], FriendlyRecurringTasks::Generator.next_date_preview(issue, @closer)
    close!(issue)
    assert_equal Date.new(2026, 10, 19), generated_for(issue).due_date
  end

  def test_next_date_preview_for_start_only_issue_matches_generation
    issue = recurring_issue(start_date: Date.new(2026, 11, 2), due_date: nil)
    FriendlyRecurrence.find_by!(issue_id: issue.id).update_column(:anchor_date, Date.new(2026, 11, 2))
    preview = FriendlyRecurringTasks::Generator.next_date_preview(issue.reload, @closer)
    assert_equal :start, preview.last
    close!(issue)
    nxt = generated_for(issue)
    assert_equal preview.first, nxt.start_date
    assert_nil nxt.due_date
  end

  def test_next_date_preview_is_nil_for_broken_rule
    issue = recurring_issue
    FriendlyRecurrence.find_by!(issue_id: issue.id).update_column(:mode, 'hourly')
    assert_nil FriendlyRecurringTasks::Generator.next_date_preview(issue.reload, @closer)
  end
end
