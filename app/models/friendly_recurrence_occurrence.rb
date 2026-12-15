# frozen_string_literal: true

class FriendlyRecurrenceOccurrence < ApplicationRecord
  belongs_to :source_issue, class_name: 'Issue'
  belongs_to :generated_issue, class_name: 'Issue'

  validates :source_issue_id, uniqueness: true
  validates :generated_issue_id, uniqueness: true
end
