# frozen_string_literal: true

class CreateFriendlyRecurrences < ActiveRecord::Migration[7.2]
  def change
    create_table :friendly_recurrences do |t|
      t.integer :issue_id, null: false
      t.string :mode, null: false, limit: 16
      t.integer :every, null: false, default: 1
      t.string :unit, null: false, default: 'days', limit: 8
      t.date :anchor_date, null: false
      t.string :last_error, limit: 255
      t.integer :author_id
      t.integer :lock_version, null: false, default: 0
      t.timestamps
    end
    add_index :friendly_recurrences, :issue_id, unique: true, name: 'idx_frt_rules_issue'
    add_foreign_key :friendly_recurrences, :issues, column: :issue_id, on_delete: :cascade
    add_foreign_key :friendly_recurrences, :users, column: :author_id, on_delete: :nullify

    create_table :friendly_recurrence_occurrences do |t|
      t.integer :source_issue_id, null: false
      t.integer :generated_issue_id, null: false
      t.datetime :created_at, null: false
    end
    add_index :friendly_recurrence_occurrences, :source_issue_id, unique: true, name: 'idx_frt_occ_source'
    add_index :friendly_recurrence_occurrences, :generated_issue_id, unique: true, name: 'idx_frt_occ_generated'
    add_foreign_key :friendly_recurrence_occurrences, :issues, column: :source_issue_id, on_delete: :cascade
    add_foreign_key :friendly_recurrence_occurrences, :issues, column: :generated_issue_id, on_delete: :cascade
  end
end
