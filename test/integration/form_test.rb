# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class FormIntegrationTest < Redmine::IntegrationTest
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues, :workflows, :user_preferences

  def setup
    log_user('admin', 'admin')
  end

  def test_new_issue_form_renders_select_with_none_selected
    get '/projects/ecookbook/issues/new'
    assert_response :success
    assert_select 'select#friendly_recurrence_mode' do
      assert_select 'option[value=none][selected]'
      assert_select 'option[value=weekly]'
      assert_select 'option[value=custom]'
    end
    assert_select 'input#friendly_recurrence_every[min=1][max=999]'
    assert_select 'select#friendly_recurrence_unit option[value=months]'
  end

  def test_edit_form_preselects_stored_rule
    issue = recurring_issue(mode: 'custom', every: 2, unit: 'weeks')
    get "/issues/#{issue.id}/edit"
    assert_response :success
    assert_select 'select#friendly_recurrence_mode option[value=custom][selected]'
    assert_select 'input#friendly_recurrence_every[value=2]'
    assert_select 'select#friendly_recurrence_unit option[value=weeks][selected]'
  end

  def test_create_with_rule_saves_rule_with_anchor
    assert_difference 'Issue.count', 1 do
      post '/projects/ecookbook/issues', params: {
        issue: { subject: 'Weekly report', tracker_id: 1, start_date: '2026-10-01', due_date: '2026-10-12' },
        friendly_recurrence: { mode: 'weekly' }
      }
    end
    issue = Issue.order(:id).last
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_equal 'weekly', rule.mode
    assert_equal Date.new(2026, 10, 12), rule.anchor_date
  end

  def test_update_changes_and_removes_rule
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { notes: 'change' }, friendly_recurrence: { mode: 'custom', every: '3', unit: 'months' } }
    assert_response :redirect
    rule = FriendlyRecurrence.find_by!(issue_id: issue.id)
    assert_equal %w[custom months], [rule.mode, rule.unit]
    assert_equal 3, rule.every
    put "/issues/#{issue.id}", params: { issue: { notes: 'stop' }, friendly_recurrence: { mode: 'none' } }
    assert_nil FriendlyRecurrence.find_by(issue_id: issue.id)
  end

  def test_update_without_param_keeps_rule
    issue = recurring_issue
    put "/issues/#{issue.id}", params: { issue: { subject: 'renamed' } }
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_rest_api_update_keeps_rule
    issue = recurring_issue
    with_settings(rest_api_enabled: '1') do
      put "/issues/#{issue.id}.json", params: { issue: { subject: 'via api' } },
          headers: { 'Authorization' => ActionController::HttpAuthentication::Basic.encode_credentials('admin', 'admin') }
      assert_response :no_content
    end
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_validation_error_rerender_keeps_chosen_mode
    post '/projects/ecookbook/issues', params: {
      issue: { subject: '', tracker_id: 1 }, friendly_recurrence: { mode: 'monthly' }
    }
    assert_response :success
    assert_select 'select#friendly_recurrence_mode option[value=monthly][selected]'
  end

  def test_user_without_edit_permission_sees_no_field_and_params_are_ignored
    issue = recurring_issue
    user = member_with(%i[add_issue_notes], 'frt_noter')
    post '/logout'
    log_user(user.login, 'frt12345')
    get "/issues/#{issue.id}/edit"
    assert_response :success
    assert_select 'select#friendly_recurrence_mode', 0
    put "/issues/#{issue.id}", params: { issue: { notes: 'hi' }, friendly_recurrence: { mode: 'none' } }
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end

  def test_disabled_plugin_hides_field_and_ignores_params
    issue = recurring_issue
    with_frt_settings('enabled' => '0') do
      get "/issues/#{issue.id}/edit"
      assert_select 'select#friendly_recurrence_mode', 0
      put "/issues/#{issue.id}", params: { issue: { notes: 'x' }, friendly_recurrence: { mode: 'none' } }
    end
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: issue.id).mode
  end
end
