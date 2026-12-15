# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class IssuePatchTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :roles, :members, :member_roles,
           :trackers, :projects_trackers, :enabled_modules, :enumerations,
           :issue_statuses, :issues

  def setup
    @editor = member_with(%i[edit_issues add_issues], 'frt_patch')
    @issue = Issue.find(1)
    FriendlyRecurrence.create!(issue: @issue, mode: 'daily', anchor_date: Date.today)
    User.current = @editor
  end

  def teardown
    User.current = nil
  end

  def test_two_saves_in_one_transaction_generate_once
    FriendlyRecurringTasks::Generator.expects(:call).once
    Issue.transaction do
      @issue.init_journal(@editor)
      @issue.status = close_status
      assert @issue.save
      @issue.init_journal(@editor)
      @issue.subject = 'second save'
      assert @issue.save
    end
  end

  def test_non_closing_save_does_not_generate
    FriendlyRecurringTasks::Generator.expects(:call).never
    @issue.init_journal(@editor)
    @issue.subject = 'plain'
    assert @issue.save
  end

  def test_generator_exception_does_not_break_the_close
    issue = recurring_issue
    User.current = User.find(1)
    FriendlyRecurringTasks::Generator.stubs(:call).raises(RuntimeError, 'boom')
    issue.init_journal(User.current)
    issue.status = close_status
    assert_nothing_raised { assert issue.save }
    assert issue.reload.closed?
  ensure
    User.current = nil
  end

  def test_stale_flag_on_open_issue_does_not_generate
    issue = recurring_issue
    User.current = User.find(1)
    FriendlyRecurringTasks::Generator.expects(:call).never
    Issue.transaction do
      issue.init_journal(User.current)
      issue.status = close_status
      issue.save!
      issue.status = open_status
      issue.save!
    end
  ensure
    User.current = nil
  end
end
