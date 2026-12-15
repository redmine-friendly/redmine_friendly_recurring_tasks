# frozen_string_literal: true

class FriendlyRecurrence < ApplicationRecord
  MODES = FriendlyRecurringTasks::MODES
  UNITS = FriendlyRecurringTasks::UNITS
  FIXED_UNITS = { 'daily' => 'days', 'weekdays' => 'days', 'weekly' => 'weeks',
                  'monthly' => 'months', 'yearly' => 'years' }.freeze

  belongs_to :issue
  belongs_to :author, class_name: 'User', optional: true

  before_validation :normalize
  validates :mode, inclusion: { in: MODES }
  validates :unit, inclusion: { in: UNITS }
  validates :every, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 999 }
  validates :anchor_date, presence: true
  validates :issue_id, uniqueness: true

  def custom?
    mode == 'custom'
  end

  def rule_changed?
    new_record? || mode_changed? || every_changed? || unit_changed?
  end

  private

  def normalize
    return if custom?

    self.every = 1
    self.unit = FIXED_UNITS[mode] if FIXED_UNITS.key?(mode)
  end
end
