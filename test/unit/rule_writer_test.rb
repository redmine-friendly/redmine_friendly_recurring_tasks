# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class RuleWriterTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues

  W = FriendlyRecurringTasks::RuleWriter

  def setup
    @editor = member_with(%i[edit_issues add_issues], 'frt_writer')
    @issue = Issue.find(1)
    @issue.update_columns(start_date: Date.new(2026, 10, 5), due_date: Date.new(2026, 10, 12))
    @issue.reload
  end

  def test_stage_copies_params_as_string_hash
    params = ActionController::Parameters.new(friendly_recurrence: { mode: 'custom', every: '2', unit: 'weeks' })
    W.stage(@issue, params)
    assert_equal({ 'mode' => 'custom', 'every' => '2', 'unit' => 'weeks', 'stop' => '' }, @issue.frt_rule_params)
  end

  def test_stage_ignores_missing_or_malformed_param
    W.stage(@issue, ActionController::Parameters.new(issue: { subject: 'x' }))
    assert_nil @issue.frt_rule_params
    W.stage(@issue, ActionController::Parameters.new(friendly_recurrence: 'weekly'))
    assert_nil @issue.frt_rule_params
  end

  def test_apply_creates_rule_with_anchor_from_due_date
    W.apply(@issue, { 'mode' => 'weekly' }, @editor)
    rule = FriendlyRecurrence.find_by!(issue_id: @issue.id)
    assert_equal %w[weekly weeks], [rule.mode, rule.unit]
    assert_equal 1, rule.every
    assert_equal Date.new(2026, 10, 12), rule.anchor_date
    assert_equal @editor, rule.author
  end

  def test_apply_anchor_falls_back_to_start_date_then_today
    @issue.update_columns(due_date: nil)
    W.apply(@issue.reload, { 'mode' => 'daily' }, @editor)
    assert_equal Date.new(2026, 10, 5), FriendlyRecurrence.find_by!(issue_id: @issue.id).anchor_date
    FriendlyRecurrence.where(issue_id: @issue.id).delete_all
    @issue.update_columns(start_date: nil)
    W.apply(@issue.reload, { 'mode' => 'daily' }, @editor)
    assert_equal User.current.today, FriendlyRecurrence.find_by!(issue_id: @issue.id).anchor_date
  end

  def test_apply_custom_clamps_every_and_unit
    W.apply(@issue, { 'mode' => 'custom', 'every' => '5000', 'unit' => 'decades' }, @editor)
    rule = FriendlyRecurrence.find_by!(issue_id: @issue.id)
    assert_equal [999, 'days'], [rule.every, rule.unit]
    W.apply(@issue.reload, { 'mode' => 'custom', 'every' => '0', 'unit' => 'months' }, @editor)
    assert_equal [1, 'months'], [rule.reload.every, rule.unit]
  end

  def test_apply_none_deletes_rule
    FriendlyRecurrence.create!(issue: @issue, mode: 'daily', anchor_date: Date.today)
    W.apply(@issue.reload, { 'mode' => 'none' }, @editor)
    assert_nil FriendlyRecurrence.find_by(issue_id: @issue.id)
    assert_nil @issue.friendly_recurrence
  end

  def test_apply_rule_change_resets_anchor_but_other_saves_keep_it
    FriendlyRecurrence.create!(issue: @issue, mode: 'weekly', anchor_date: Date.new(2026, 1, 1))
    before = FriendlyRecurrence.find_by!(issue_id: @issue.id)
    W.apply(@issue.reload, { 'mode' => 'weekly' }, @editor)
    same = FriendlyRecurrence.find_by!(issue_id: @issue.id)
    assert_equal Date.new(2026, 1, 1), same.anchor_date
    assert_equal [before.author_id, before.lock_version], [same.author_id, same.lock_version]
    W.apply(@issue.reload, { 'mode' => 'monthly' }, @editor)
    assert_equal Date.new(2026, 10, 12), FriendlyRecurrence.find_by!(issue_id: @issue.id).anchor_date
  end

  def test_apply_ignores_unknown_mode_and_unauthorized_user
    W.apply(@issue, { 'mode' => 'hourly' }, @editor)
    assert_nil FriendlyRecurrence.find_by(issue_id: @issue.id)
    blind = member_with([], 'frt_blind')
    W.apply(@issue, { 'mode' => 'weekly' }, blind)
    assert_nil FriendlyRecurrence.find_by(issue_id: @issue.id)
    with_frt_settings('enabled' => '0') { W.apply(@issue, { 'mode' => 'weekly' }, @editor) }
    assert_nil FriendlyRecurrence.find_by(issue_id: @issue.id)
  end

  def test_issue_save_applies_staged_params_and_clears_them
    User.current = @editor
    @issue.frt_rule_params = { 'mode' => 'monthly' }
    @issue.init_journal(@editor)
    @issue.subject = 'changed'
    assert @issue.save
    assert_nil @issue.frt_rule_params
    assert_equal 'monthly', FriendlyRecurrence.find_by!(issue_id: @issue.id).mode
  ensure
    User.current = nil
  end

  def test_issue_associations
    rule = FriendlyRecurrence.create!(issue: @issue, mode: 'daily', anchor_date: Date.today)
    occ = FriendlyRecurrenceOccurrence.create!(source_issue: @issue, generated_issue: Issue.find(2))
    assert_equal rule, @issue.reload.friendly_recurrence
    assert_equal occ, @issue.friendly_recurrence_as_source
    assert_equal occ, Issue.find(2).friendly_recurrence_as_generated
  end

  def test_apply_survives_unique_conflict_inside_transaction
    original = FriendlyRecurrence.create!(issue: @issue, mode: 'weekly', anchor_date: Date.new(2026, 1, 1))
    FriendlyRecurrence.stubs(:find_by).returns(nil)
    FriendlyRecurrence.any_instance.stubs(:valid?).returns(true)
    Issue.transaction do
      W.apply(@issue, { 'mode' => 'daily' }, @editor)
      @issue.update_column(:subject, 'still works')
    end
    FriendlyRecurrence.unstub(:find_by)
    FriendlyRecurrence.any_instance.unstub(:valid?)
    assert_equal 'still works', Issue.find(@issue.id).subject
    assert_equal %w[weekly], [original.reload.mode]
  end

  def test_apply_blank_mode_keeps_rule
    FriendlyRecurrence.create!(issue: @issue, mode: 'daily', anchor_date: Date.today)
    W.apply(@issue.reload, { 'mode' => '' }, @editor)
    assert_equal 'daily', FriendlyRecurrence.find_by!(issue_id: @issue.id).mode
  end

  def test_stage_accepts_plain_string_keyed_hash
    W.stage(@issue, { 'friendly_recurrence' => { 'mode' => 'weekly' } })
    assert_equal({ 'mode' => 'weekly', 'every' => '', 'unit' => '', 'stop' => '' }, @issue.frt_rule_params)
  end

  def test_first_due_date_reanchors_rule
    issue = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'no dates', start_date: nil, due_date: nil)
    rule = FriendlyRecurrence.create!(issue: issue, mode: 'weekly', anchor_date: Date.new(2026, 10, 14))
    issue.reload
    issue.init_journal(User.find(1))
    issue.due_date = Date.new(2026, 10, 16)
    assert issue.save
    assert_equal Date.new(2026, 10, 16), rule.reload.anchor_date
  end

  def test_changing_an_existing_due_date_keeps_anchor
    issue = recurring_issue
    issue.init_journal(User.find(1))
    issue.due_date = Date.new(2026, 11, 30)
    assert issue.save
    assert_equal Date.new(2026, 10, 12), FriendlyRecurrence.find_by!(issue_id: issue.id).anchor_date
  end

  def test_first_start_date_reanchors_when_no_due_date
    issue = Issue.generate!(project_id: 1, tracker_id: 1, author_id: 2, status_id: 1, subject: 'no dates', start_date: nil, due_date: nil)
    rule = FriendlyRecurrence.create!(issue: issue, mode: 'daily', anchor_date: Date.new(2026, 10, 14))
    issue.reload
    issue.init_journal(User.find(1))
    issue.start_date = Date.new(2026, 10, 20)
    assert issue.save
    assert_equal Date.new(2026, 10, 20), rule.reload.anchor_date
  end

  def test_stage_carries_stop_flag
    params = ActionController::Parameters.new(friendly_recurrence: { mode: 'weekly', stop: '1' })
    W.stage(@issue, params)
    assert_equal '1', @issue.frt_rule_params['stop']
  end

  def test_apply_stop_deletes_rule_regardless_of_mode
    FriendlyRecurrence.create!(issue: @issue, mode: 'weekly', anchor_date: Date.today)
    W.apply(@issue.reload, { 'mode' => 'monthly', 'stop' => '1' }, @editor)
    assert_nil FriendlyRecurrence.find_by(issue_id: @issue.id)
  end

  def test_apply_stop_without_permission_is_ignored
    FriendlyRecurrence.create!(issue: @issue, mode: 'weekly', anchor_date: Date.today)
    blind = member_with([], 'frt_blind2')
    W.apply(@issue.reload, { 'mode' => 'weekly', 'stop' => '1' }, blind)
    assert_equal 'weekly', FriendlyRecurrence.find_by!(issue_id: @issue.id).mode
  end
end
