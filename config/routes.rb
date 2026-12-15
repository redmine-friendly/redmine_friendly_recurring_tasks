# frozen_string_literal: true

Rails.application.routes.draw do
  post 'issues/:issue_id/friendly_recurrence/stop',
       to: 'friendly_recurrences#stop',
       as: 'friendly_recurrence_stop', constraints: { issue_id: /\d+/ }
end
