# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class PluginRegistrationTest < ActiveSupport::TestCase
  fixtures :issue_statuses

  def test_plugin_is_registered_with_settings
    plugin = Redmine::Plugin.find(:redmine_friendly_recurring_tasks)
    assert_equal({ 'enabled' => '1' }, plugin.settings[:default])
  end

  def test_enabled_follows_setting
    with_frt_settings('enabled' => '1') { assert FriendlyRecurringTasks.enabled? }
    with_frt_settings('enabled' => '0') { assert_not FriendlyRecurringTasks.enabled? }
  end

  def test_locales_have_all_mode_and_unit_labels
    %w[cs en].each do |locale|
      I18n.with_locale(locale) do
        (FriendlyRecurringTasks::MODES + %w[none]).each { |m| assert_no_match(/translation missing/i, I18n.t(:"frt_mode_#{m}")) }
        FriendlyRecurringTasks::UNITS.each { |u| assert_no_match(/translation missing/i, I18n.t(:"frt_unit_#{u}")) }
      end
    end
  end

  def test_terminating_statuses_default_to_rejected_by_name
    with_frt_settings({}) do
      assert_equal [6], FriendlyRecurringTasks.terminating_status_ids
      assert FriendlyRecurringTasks.terminating_status?(IssueStatus.find(6))
      assert_not FriendlyRecurringTasks.terminating_status?(IssueStatus.find(5))
    end
  end

  def test_terminating_default_matches_czech_name_variants
    IssueStatus.find(6).update_column(:name, "Odm\u00EDtnut\u00FD")
    with_frt_settings({}) { assert_equal [6], FriendlyRecurringTasks.terminating_status_ids }
    IssueStatus.find(6).update_column(:name, 'Done')
    with_frt_settings({}) { assert_equal [], FriendlyRecurringTasks.terminating_status_ids }
  end

  def test_terminating_statuses_follow_setting_and_ignore_open_ones
    with_frt_settings('terminating_status_ids' => ['', '5', '1']) do
      assert_equal [5], FriendlyRecurringTasks.terminating_status_ids
    end
    with_frt_settings('terminating_status_ids' => ['']) do
      assert_equal [], FriendlyRecurringTasks.terminating_status_ids
    end
  end
end
