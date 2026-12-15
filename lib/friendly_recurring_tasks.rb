# frozen_string_literal: true

module FriendlyRecurringTasks
  TRUE_VALUES = [true, 1, '1', 'true', 't'].freeze
  MODES = %w[daily weekdays weekly monthly yearly custom].freeze
  UNITS = %w[days weeks months years].freeze
  NONE = 'none'
  PARAM_KEY = :friendly_recurrence
  TERMINATING_DEFAULT_NAME = /\A(rejected|odm\u00EDtnut|zam\u00EDtnut)/i

  def self.settings
    raw = Setting.plugin_redmine_friendly_recurring_tasks
    raw.respond_to?(:to_h) ? raw.to_h.stringify_keys : {}
  end

  def self.enabled?
    TRUE_VALUES.include?(settings['enabled'])
  end

  # Closed statuses that end a recurrence instead of generating the next
  # occurrence. Without a saved choice, closed statuses named like Rejected.
  def self.terminating_status_ids(raw = settings['terminating_status_ids'])
    closed = IssueStatus.where(is_closed: true)
    return closed.select { |s| s.name.to_s.match?(TERMINATING_DEFAULT_NAME) }.map(&:id) if raw.nil?

    ids = Array(raw).map(&:to_s).reject(&:blank?).map(&:to_i)
    closed.where(id: ids).pluck(:id)
  end

  def self.terminating_status?(status)
    status.present? && terminating_status_ids.include?(status.id)
  end

  # Text persisted into journals: always in the instance default language.
  def self.t(key, **args)
    ::I18n.t(key, **args, locale: Setting.default_language)
  end

  def self.mode_options
    [[::I18n.t(:frt_mode_none), NONE]] + MODES.map { |m| [::I18n.t(:"frt_mode_#{m}"), m] }
  end

  def self.unit_options
    UNITS.map { |u| [::I18n.t(:"frt_unit_#{u}"), u] }
  end

  # Human summary of a rule in the current user's language.
  def self.summary(rule)
    return ::I18n.t(:"frt_mode_#{rule.mode}") unless rule.custom?

    ::I18n.t(:frt_custom_summary, every: rule.every, unit: ::I18n.t(:"frt_unit_#{rule.unit}"))
  end
end
