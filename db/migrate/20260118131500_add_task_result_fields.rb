class AddTaskResultFields < ActiveRecord::Migration[8.1]
  def change
    add_column :provisioning_tasks, :result_data, :jsonb, default: {}, null: false
    add_column :provisioning_tasks, :started_at, :datetime
    add_column :provisioning_tasks, :finished_at, :datetime
    add_column :provisioning_tasks, :duration_ms, :integer
  end
end
