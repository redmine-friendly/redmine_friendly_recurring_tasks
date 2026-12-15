# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class StopEndpointIntegrationTest < Redmine::IntegrationTest
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues, :workflows, :user_preferences

  def test_editor_can_stop_from_the_issue_page
    issue = recurring_issue
    log_user('admin', 'admin')
    get "/issues/#{issue.id}"
    assert_select 'a.frt-stop-link[href=?][data-method=post]', "/issues/#{issue.id}/friendly_recurrence/stop"
    assert_select 'span.frt-badge a.frt-badge-stop[data-method=post]', text: "\u00D7"
    post "/issues/#{issue.id}/friendly_recurrence/stop"
    assert_redirected_to "/issues/#{issue.id}"
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
    assert_includes issue.reload.journals.map(&:notes), FriendlyRecurringTasks.t(:frt_journal_stopped)
    follow_redirect!
    assert_select 'a.frt-stop-link', 0
  end

  def test_viewer_sees_no_link_and_gets_403
    issue = recurring_issue
    viewer = member_with(%i[view_issues], 'frt_stop_viewer')
    log_user(viewer.login, 'frt12345')
    get "/issues/#{issue.id}"
    assert_select 'a.frt-stop-link', 0
    assert_select 'a.frt-badge-stop', 0
    post "/issues/#{issue.id}/friendly_recurrence/stop"
    assert_response :forbidden
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_stop_without_rule_or_disabled_plugin
    issue = recurring_issue
    log_user('admin', 'admin')
    with_frt_settings('enabled' => '0') do
      post "/issues/#{issue.id}/friendly_recurrence/stop"
      assert_response :not_found
    end
    post '/issues/1/friendly_recurrence/stop'
    assert_redirected_to '/issues/1'
    post '/issues/999999/friendly_recurrence/stop'
    assert_response :not_found
  end
end
