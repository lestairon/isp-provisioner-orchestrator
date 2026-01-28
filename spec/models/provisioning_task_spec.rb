# frozen_string_literal: true

require "rails_helper"

RSpec.describe ProvisioningTask do
  describe "associations" do
    it { is_expected.to belong_to(:service_order) }
  end

  describe "validations" do
    subject { build(:provisioning_task) }

    it { is_expected.to validate_presence_of(:kind) }
    it { is_expected.to validate_inclusion_of(:kind).in_array(ProvisioningTask::KINDS) }
    it { is_expected.to validate_presence_of(:state) }
    it { is_expected.to validate_presence_of(:idempotency_key) }
    it { is_expected.to validate_uniqueness_of(:idempotency_key) }
  end

  describe "enums" do
    it "defines state enum correctly" do
      expect(described_class.states).to eq({
        "pending" => 0,
        "running" => 1,
        "succeeded" => 2,
        "failed" => 3,
        "retrying" => 4,
        "cancelled" => 5
      })
    end
  end

  describe "DB uniqueness constraint" do
    it "raises error on duplicate idempotency_key at DB level" do
      existing_task = create(:provisioning_task)

      expect {
        # Bypass model validation to test DB constraint
        ProvisioningTask.connection.execute(<<~SQL)
          INSERT INTO provisioning_tasks (service_order_id, kind, state, attempt_count, idempotency_key, created_at, updated_at)
          VALUES (#{existing_task.service_order_id}, 'validate_order', 0, 0, '#{existing_task.idempotency_key}', NOW(), NOW())
        SQL
      }.to raise_error(ActiveRecord::StatementInvalid, /duplicate key value/)
    end
  end

  describe "scopes" do
    describe ".ordered" do
      it "returns tasks ordered by created_at" do
        service_order = create(:service_order)
        task1 = create(:provisioning_task, service_order: service_order, kind: "validate_order", created_at: 2.minutes.ago)
        task2 = create(:provisioning_task, service_order: service_order, kind: "allocate_network", created_at: 1.minute.ago)
        task3 = create(:provisioning_task, service_order: service_order, kind: "generate_config", created_at: Time.current)

        expect(described_class.ordered).to eq([task1, task2, task3])
      end
    end
  end
end
