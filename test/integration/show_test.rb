# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class ShowIntegrationTest < Redmine::IntegrationTest
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues, :workflows, :user_preferences

  def setup
    log_user('admin', 'admin')
  end

  def test_shows_recurrence_summary
    issue = recurring_issue(mode: 'custom', every: 2, unit: 'weeks')
    get "/issues/#{issue.id}"
    assert_response :success
    assert_select '.frt-attributes .attribute.frt-recurrence .value', text: /#{Regexp.escape(I18n.t(:frt_custom_summary, every: 2, unit: I18n.t(:frt_unit_weeks)))}/
  end

  def test_shows_next_and_previous_occurrence_links
    old = recurring_issue
    nxt = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'next')
    FriendlyRecurrenceOccurrence.create!(source_issue: old, generated_issue: nxt)
    get "/issues/#{old.id}"
    assert_select '.frt-attributes .attribute.frt-next .value a[href=?]', "/issues/#{nxt.id}"
    get "/issues/#{nxt.id}"
    assert_select '.frt-attributes .attribute.frt-previous .value a[href=?]', "/issues/#{old.id}"
  end

  def test_shows_failure_hint
    issue = recurring_issue
    FriendlyRecurrence.find_by!(issue_id: issue.id).update_column(:last_error, 'boom')
    get "/issues/#{issue.id}"
    assert_select '.frt-attributes .frt-failed', text: I18n.t(:frt_show_failed, error: 'boom')
  end

  def test_hides_link_to_invisible_occurrence
    old = recurring_issue
    nxt = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'secret', is_private: true)
    FriendlyRecurrenceOccurrence.create!(source_issue: old, generated_issue: nxt)
    viewer = member_with(%i[view_issues], 'frt_show_viewer')
    post '/logout'
    log_user(viewer.login, 'frt12345')
    get "/issues/#{old.id}"
    assert_response :success
    assert_select '.frt-attributes .attribute.frt-next', 0
    assert_select 'a[href=?]', "/issues/#{nxt.id}", 0
  end

  def test_nothing_rendered_without_rule_or_links_or_when_disabled
    plain = Issue.find(1)
    get "/issues/#{plain.id}"
    assert_select '.frt-attributes', 0
    issue = recurring_issue
    with_frt_settings('enabled' => '0') do
      get "/issues/#{issue.id}"
      assert_select '.frt-attributes', 0
    end
  end

  def test_hides_link_to_invisible_previous_occurrence
    old = recurring_issue(is_private: true)
    nxt = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'public next')
    FriendlyRecurrenceOccurrence.create!(source_issue: old, generated_issue: nxt)
    viewer = member_with(%i[view_issues], 'frt_show_viewer2')
    post '/logout'
    log_user(viewer.login, 'frt12345')
    get "/issues/#{nxt.id}"
    assert_response :success
    assert_select '.frt-attributes .attribute.frt-previous', 0
    assert_select 'a[href=?]', "/issues/#{old.id}", 0
  end

  def test_badge_template_for_open_recurring_issue
    issue = recurring_issue
    get "/issues/#{issue.id}"
    assert_select 'span.frt-badge[data-frt-badge]', text: /#{Regexp.escape(I18n.t(:frt_badge, text: I18n.t(:frt_mode_weekly)))}/
  end

  def test_badge_links_to_next_occurrence_on_closed_issue
    old = recurring_issue
    nxt = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'next')
    FriendlyRecurrenceOccurrence.create!(source_issue: old, generated_issue: nxt)
    FriendlyRecurrence.find_by!(issue_id: old.id).update!(issue: nxt)
    old.update_columns(status_id: 5)
    get "/issues/#{old.id}"
    assert_select 'span.frt-badge a[href=?]', "/issues/#{nxt.id}"
    assert_select 'span.frt-badge', text: I18n.t(:frt_badge, text: "##{nxt.id}")
  end

  def test_no_badge_without_rule_or_links
    get '/issues/1'
    assert_select 'span.frt-badge', 0
  end
end
