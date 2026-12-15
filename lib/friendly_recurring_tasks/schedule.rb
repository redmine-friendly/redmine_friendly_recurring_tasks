# frozen_string_literal: true

module FriendlyRecurringTasks
  module Schedule
    module_function

    MAX_STEPS = 100_000

    def next_date(anchor:, mode:, every:, unit:, after:)
      raise ArgumentError, "unknown mode #{mode}" unless MODES.include?(mode)
      return next_weekday(after) if mode == 'weekdays'

      raise ArgumentError, "unknown unit #{unit}" if mode == 'custom' && !UNITS.include?(unit)

      n = 1
      loop do
        date = candidate(anchor, mode, every, unit, n)
        return date if date > after

        n += 1
        raise ArgumentError, 'no next date found' if n > MAX_STEPS
      end
    end

    def next_dates(start_date:, due_date:, anchor:, mode:, every:, unit:, today:)
      after = [today, due_date || start_date].compact.max
      date = next_date(anchor: anchor, mode: mode, every: every, unit: unit, after: after)
      if due_date && start_date
        [date - (due_date - start_date).to_i, date]
      elsif due_date
        [nil, date]
      elsif start_date
        [date, nil]
      else
        [nil, date]
      end
    end

    def candidate(anchor, mode, every, unit, n)
      case mode
      when 'daily' then anchor + n
      when 'weekly' then anchor + (7 * n)
      when 'monthly' then anchor >> n
      when 'yearly' then anchor >> (12 * n)
      when 'custom'
        case unit
        when 'days' then anchor + (every * n)
        when 'weeks' then anchor + (7 * every * n)
        when 'months' then anchor >> (every * n)
        when 'years' then anchor >> (12 * every * n)
        end
      end
    end

    def next_weekday(after)
      date = after + 1
      date += 1 while date.saturday? || date.sunday?
      date
    end
  end
end
