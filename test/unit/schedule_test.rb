# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class ScheduleTest < ActiveSupport::TestCase
  S = FriendlyRecurringTasks::Schedule

  def nxt(anchor, mode, after, every: 1, unit: 'days')
    S.next_date(anchor: anchor, mode: mode, every: every, unit: unit, after: after)
  end

  def test_daily_weekly_yearly_from_anchor
    assert_equal Date.new(2026, 10, 13), nxt(Date.new(2026, 10, 12), 'daily', Date.new(2026, 10, 12))
    assert_equal Date.new(2026, 10, 19), nxt(Date.new(2026, 10, 12), 'weekly', Date.new(2026, 10, 12))
    assert_equal Date.new(2027, 10, 12), nxt(Date.new(2026, 10, 12), 'yearly', Date.new(2026, 10, 12))
  end

  def test_skips_elapsed_periods_to_first_future_date
    # weekly anchored on Mon 2026-10-05, closed three weeks late on Wed 2026-10-28
    assert_equal Date.new(2026, 11, 2), nxt(Date.new(2026, 10, 5), 'weekly', Date.new(2026, 10, 28))
  end

  def test_result_is_strictly_after_the_after_date
    assert_equal Date.new(2026, 10, 19), nxt(Date.new(2026, 10, 5), 'weekly', Date.new(2026, 10, 12))
  end

  def test_monthly_from_31st_has_no_drift
    anchor = Date.new(2026, 1, 31)
    assert_equal Date.new(2026, 2, 28), nxt(anchor, 'monthly', Date.new(2026, 1, 31))
    assert_equal Date.new(2026, 3, 31), nxt(anchor, 'monthly', Date.new(2026, 2, 28))
    assert_equal Date.new(2026, 4, 30), nxt(anchor, 'monthly', Date.new(2026, 3, 31))
    assert_equal Date.new(2026, 5, 31), nxt(anchor, 'monthly', Date.new(2026, 4, 30))
  end

  def test_yearly_from_feb_29
    anchor = Date.new(2024, 2, 29)
    assert_equal Date.new(2025, 2, 28), nxt(anchor, 'yearly', Date.new(2024, 2, 29))
    assert_equal Date.new(2028, 2, 29), nxt(anchor, 'yearly', Date.new(2027, 2, 28))
  end

  def test_weekdays_skip_weekends
    assert_equal Date.new(2026, 10, 12), nxt(Date.new(2026, 10, 9), 'weekdays', Date.new(2026, 10, 9))   # Fri -> Mon
    assert_equal Date.new(2026, 10, 12), nxt(Date.new(2026, 10, 9), 'weekdays', Date.new(2026, 10, 10))  # Sat -> Mon
    assert_equal Date.new(2026, 10, 14), nxt(Date.new(2026, 10, 9), 'weekdays', Date.new(2026, 10, 13))  # Tue -> Wed
  end

  def test_custom_units_with_step
    anchor = Date.new(2026, 1, 31)
    assert_equal Date.new(2026, 2, 3), nxt(anchor, 'custom', Date.new(2026, 1, 31), every: 3, unit: 'days')
    assert_equal Date.new(2026, 2, 14), nxt(anchor, 'custom', Date.new(2026, 1, 31), every: 2, unit: 'weeks')
    assert_equal Date.new(2026, 4, 30), nxt(anchor, 'custom', Date.new(2026, 1, 31), every: 3, unit: 'months')
    assert_equal Date.new(2028, 1, 31), nxt(anchor, 'custom', Date.new(2026, 1, 31), every: 2, unit: 'years')
  end

  def test_rejects_unknown_mode_or_unit
    assert_raises(ArgumentError) { nxt(Date.today, 'hourly', Date.today) }
    assert_raises(ArgumentError) { nxt(Date.today, 'custom', Date.today, every: 1, unit: 'decades') }
  end

  def test_next_dates_keeps_duration_and_handles_missing_dates
    today = Date.new(2026, 10, 14)
    args = { anchor: Date.new(2026, 10, 12), mode: 'weekly', every: 1, unit: 'weeks', today: today }
    assert_equal [Date.new(2026, 10, 12), Date.new(2026, 10, 19)],
                 S.next_dates(start_date: Date.new(2026, 10, 5), due_date: Date.new(2026, 10, 12), **args)
    assert_equal [nil, Date.new(2026, 10, 19)], S.next_dates(start_date: nil, due_date: Date.new(2026, 10, 12), **args)
    assert_equal [Date.new(2026, 10, 19), nil], S.next_dates(start_date: Date.new(2026, 10, 12), due_date: nil, **args)
    assert_equal [nil, Date.new(2026, 10, 19)], S.next_dates(start_date: nil, due_date: nil, **args)
  end

  def test_next_dates_respects_manually_postponed_due_date
    # due moved to 2026-11-30 by hand; next must be after that, not just after today
    result = S.next_dates(start_date: nil, due_date: Date.new(2026, 11, 30), anchor: Date.new(2026, 10, 12),
                          mode: 'weekly', every: 1, unit: 'weeks', today: Date.new(2026, 10, 14))
    assert_equal [nil, Date.new(2026, 12, 7)], result
  end
end
