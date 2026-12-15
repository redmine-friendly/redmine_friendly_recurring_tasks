# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class CloseNoticeIntegrationTest < Redmine::IntegrationTest
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues, :workflows, :user_preferences

  def setup
    log_user('admin', 'admin')
    travel_to Time.zone.local(2026, 10, 14, 9, 0, 0)
  end

  def teardown
    travel_back
  end

  def test_edit_form_shows_close_notice_with_next_date_and_status_sets
    issue = recurring_issue
    get "/issues/#{issue.id}/edit"
    assert_response :success
    assert_select '.frt-close-notice[data-closed-ids="5,6"][data-terminating-ids="6"]' do
      assert_select '.frt-close-repeat', text: I18n.t(:frt_close_notice_repeat, summary: I18n.t(:frt_mode_weekly), date: I18n.l(Date.new(2026, 10, 19)))
      assert_select '.frt-close-terminate'
      assert_select 'input[type=checkbox][name=?]', 'friendly_recurrence[stop]'
    end
  end

  def test_notice_on_already_closed_issue_shows_summary_only
    issue = recurring_issue
    issue.update_columns(status_id: close_status.id)
    get "/issues/#{issue.id}/edit"
    assert_select '.frt-close-notice[data-already-closed="1"]' do
      assert_select '.frt-close-summary:not([style])', text: I18n.t(:frt_close_notice_summary, summary: I18n.t(:frt_mode_weekly))
      assert_select '.frt-close-repeat[style*="none"]'
    end
  end

  def test_stop_with_open_status_removes_rule_and_notes_journal
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      put "/issues/#{issue.id}", params: { issue: { status_id: 2 }, friendly_recurrence: { mode: 'weekly', stop: '1' } }
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_stopped)
  end

  def test_stop_checkbox_keeps_state_on_rerender
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { subject: '' }, friendly_recurrence: { mode: 'weekly', stop: '1' } }
    assert_response :success
    assert_select 'input#friendly_recurrence_stop[checked]'
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_bulk_close_with_terminating_status_ends_recurrence
    a = recurring_issue
    b = recurring_issue(subject: 'B')
    assert_no_difference 'Issue.count' do
      post '/issues/bulk_update', params: { ids: [a.id, b.id], issue: { status_id: 6 } }
    end
    assert_equal 0, FriendlyRecurrence.where(issue_id: [a.id, b.id]).count
  end

  def test_notice_on_already_closed_issue_shows_summary_only
    issue = recurring_issue
    issue.update_columns(status_id: close_status.id)
    get "/issues/#{issue.id}/edit"
    assert_select '.frt-close-notice[data-already-closed="1"]' do
      assert_select '.frt-close-summary:not([style])', text: I18n.t(:frt_close_notice_summary, summary: I18n.t(:frt_mode_weekly))
      assert_select '.frt-close-repeat[style*="none"]'
    end
  end

  def test_stop_with_open_status_removes_rule_and_notes_journal
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      put "/issues/#{issue.id}", params: { issue: { status_id: 2 }, friendly_recurrence: { mode: 'weekly', stop: '1' } }
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_stopped)
  end

  def test_stop_checkbox_keeps_state_on_rerender
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { subject: '' }, friendly_recurrence: { mode: 'weekly', stop: '1' } }
    assert_response :success
    assert_select 'input#friendly_recurrence_stop[checked]'
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_bulk_close_with_terminating_status_ends_recurrence
    a = recurring_issue
    b = recurring_issue(subject: 'B')
    assert_no_difference 'Issue.count' do
      post '/issues/bulk_update', params: { ids: [a.id, b.id], issue: { status_id: 6 } }
    end
    assert_equal 0, FriendlyRecurrence.where(issue_id: [a.id, b.id]).count
  end

  def test_edit_form_without_rule_has_no_notice
    get '/issues/1/edit'
    assert_response :success
    assert_select '.frt-close-notice', 0
  end

  def test_notice_without_dates_previews_date_from_anchor
    issue = recurring_issue(start_date: nil, due_date: nil)
    get "/issues/#{issue.id}/edit"
    assert_select '.frt-close-repeat', text: I18n.t(:frt_close_notice_repeat, summary: I18n.t(:frt_mode_weekly), date: I18n.l(Date.new(2026, 10, 21)))
  end

  def test_stop_checkbox_with_close_creates_nothing_and_removes_rule
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id }, friendly_recurrence: { mode: 'weekly', stop: '1' } }
      assert_response :redirect
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert issue.reload.closed?
  end

  def test_terminating_status_removes_rule_and_notes_journal
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      put "/issues/#{issue.id}", params: { issue: { status_id: 6 } }
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_terminated, status: IssueStatus.find(6).name)
  end

  def test_notice_hidden_when_plugin_disabled
    issue = recurring_issue
    with_frt_settings('enabled' => '0') do
      get "/issues/#{issue.id}/edit"
      assert_select '.frt-close-notice', 0
    end
  end

  def test_settings_page_lists_closed_statuses_with_default_rejected_checked
    get '/settings/plugin/redmine_friendly_recurring_tasks'
    assert_response :success
    assert_select 'input[type=checkbox][name=?][value="5"]:not([checked])', 'settings[terminating_status_ids][]'
    assert_select 'input[type=checkbox][name=?][value="6"][checked]', 'settings[terminating_status_ids][]'
    assert_select 'input[type=checkbox][name=?][value="1"]', 'settings[terminating_status_ids][]', 0
  end
end
