# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class CloseIntegrationTest < Redmine::IntegrationTest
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

  def generated_for(issue)
    FriendlyRecurrenceOccurrence.find_by(source_issue_id: issue.id)&.generated_issue
  end

  def test_close_via_form_creates_next_occurrence
    issue = recurring_issue
    assert_difference 'Issue.count', 1 do
      put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id, notes: 'done' } }
      assert_response :redirect
    end
    nxt = generated_for(issue)
    assert_equal Date.new(2026, 10, 19), nxt.due_date
    assert_equal nxt, FriendlyRecurrence.find_by!(mode: 'weekly').issue
  end

  def test_none_plus_close_in_one_save_creates_nothing
    issue = recurring_issue
    assert_no_difference 'Issue.count' do
      put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id }, friendly_recurrence: { mode: 'none' } }
    end
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
  end

  def test_period_change_plus_close_uses_new_period
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id }, friendly_recurrence: { mode: 'monthly' } }
    assert_equal Date.new(2026, 11, 12), generated_for(issue).due_date
  end

  def test_set_rule_plus_close_in_one_save_generates
    issue = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'fresh', due_date: Date.new(2026, 10, 12))
    assert_difference 'Issue.count', 1 do
      put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id }, friendly_recurrence: { mode: 'daily' } }
    end
    assert_equal Date.new(2026, 10, 15), generated_for(issue).due_date
  end

  def test_bulk_close_creates_one_occurrence_per_issue
    a = recurring_issue
    b = recurring_issue(subject: 'B', due_date: Date.new(2026, 10, 13))
    assert_difference 'Issue.count', 2 do
      post '/issues/bulk_update', params: { ids: [a.id, b.id], issue: { status_id: close_status.id } }
    end
    assert_equal [Date.new(2026, 10, 19), Date.new(2026, 10, 20)], [generated_for(a).due_date, generated_for(b).due_date]
  end

  def test_rest_api_close_creates_occurrence
    issue = recurring_issue
    with_settings(rest_api_enabled: '1') do
      assert_difference 'Issue.count', 1 do
        put "/issues/#{issue.id}.json", params: { issue: { status_id: close_status.id } },
            headers: { 'Authorization' => ActionController::HttpAuthentication::Basic.encode_credentials('admin', 'admin') }
        assert_response :no_content
      end
    end
  end

  def test_move_to_other_project_then_close_generates_there
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { project_id: 2, tracker_id: 1 } }
    assert_response :redirect
    put "/issues/#{issue.id}", params: { issue: { status_id: close_status.id } }
    assert_equal 2, generated_for(issue).project_id
  end
end
