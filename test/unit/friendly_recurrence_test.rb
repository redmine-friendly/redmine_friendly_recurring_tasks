# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class FriendlyRecurrenceTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues

  def test_valid_weekly_rule_normalizes_every_and_unit
    rule = FriendlyRecurrence.new(issue: Issue.find(1), mode: 'weekly', every: 7, unit: 'years', anchor_date: Date.today)
    assert rule.save
    assert_equal 1, rule.every
    assert_equal 'weeks', rule.unit
  end

  def test_fixed_modes_derive_unit
    expected = { 'daily' => 'days', 'weekdays' => 'days', 'weekly' => 'weeks', 'monthly' => 'months', 'yearly' => 'years' }
    expected.each do |mode, unit|
      rule = FriendlyRecurrence.new(issue: Issue.find(1), mode: mode, anchor_date: Date.today)
      rule.valid?
      assert_equal unit, rule.unit, mode
    end
  end

  def test_custom_rule_keeps_every_and_unit
    rule = FriendlyRecurrence.create!(issue: Issue.find(1), mode: 'custom', every: 3, unit: 'months', anchor_date: Date.today)
    assert_equal [3, 'months'], [rule.every, rule.unit]
    assert rule.custom?
  end

  def test_rejects_bad_mode_unit_and_every
    assert_not FriendlyRecurrence.new(issue: Issue.find(1), mode: 'hourly', anchor_date: Date.today).valid?
    assert_not FriendlyRecurrence.new(issue: Issue.find(1), mode: 'custom', every: 2, unit: 'decades', anchor_date: Date.today).valid?
    assert_not FriendlyRecurrence.new(issue: Issue.find(1), mode: 'custom', every: 0, unit: 'days', anchor_date: Date.today).valid?
    assert_not FriendlyRecurrence.new(issue: Issue.find(1), mode: 'custom', every: 1000, unit: 'days', anchor_date: Date.today).valid?
    assert_not FriendlyRecurrence.new(issue: Issue.find(1), mode: 'daily', anchor_date: nil).valid?
  end

  def test_one_rule_per_issue
    FriendlyRecurrence.create!(issue: Issue.find(1), mode: 'daily', anchor_date: Date.today)
    dup = FriendlyRecurrence.new(issue: Issue.find(1), mode: 'daily', anchor_date: Date.today)
    assert_not dup.valid?
    assert_raises(ActiveRecord::RecordNotUnique) { dup.save(validate: false) }
  end

  def test_rule_changed_detects_mode_every_unit
    rule = FriendlyRecurrence.create!(issue: Issue.find(1), mode: 'custom', every: 2, unit: 'weeks', anchor_date: Date.today)
    rule.last_error = 'x'
    assert_not rule.rule_changed?
    rule.every = 3
    assert rule.rule_changed?
  end

  def test_occurrence_is_unique_per_source_and_generated
    a = Issue.find(1)
    b = Issue.find(2)
    c = Issue.find(3)
    FriendlyRecurrenceOccurrence.create!(source_issue: a, generated_issue: b)
    assert_not FriendlyRecurrenceOccurrence.new(source_issue: a, generated_issue: c).valid?
    assert_not FriendlyRecurrenceOccurrence.new(source_issue: c, generated_issue: b).valid?
  end

  def test_deleting_issue_cascades_rule_and_occurrences
    issue = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'x')
    FriendlyRecurrence.create!(issue: issue, mode: 'daily', anchor_date: Date.today)
    FriendlyRecurrenceOccurrence.create!(source_issue: Issue.find(1), generated_issue: issue)
    issue.destroy
    assert_equal 0, FriendlyRecurrence.where(issue_id: issue.id).count
    assert_equal 0, FriendlyRecurrenceOccurrence.where(generated_issue_id: issue.id).count
  end
end
