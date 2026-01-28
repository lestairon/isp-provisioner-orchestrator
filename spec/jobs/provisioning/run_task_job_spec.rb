# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::RunTaskJob, type: :job do
  include ActiveJob::TestHelper

  let(:customer) { create(:customer, name: "Test Customer") }
  let(:device) { create(:device, customer: customer, mac: "AA:BB:CC:DD:EE:FF") }
  let(:service_order) do
    create(:service_order,
      customer: customer,
      device: device,
      plan: "basic_100mbps",
      segment: "residential"
    ).tap { |order| order.update!(state: :queued) }
  end

  # Helper to create all tasks for an order
  def create_provisioning_tasks(order)
    Provisioning::TaskPlan.call.map.with_index do |kind, index|
      create(:provisioning_task,
        service_order: order,
        kind: kind,
        state: :pending,
        attempt_count: 0,
        idempotency_key: "#{order.idempotency_key}:task:#{index}:#{kind}"
      )
    end
  end

  describe "#perform" do
    context "happy path - full provisioning workflow" do
      let!(:tasks) { create_provisioning_tasks(service_order) }

      it "completes all tasks and sets order to active" do
        # Execute all tasks sequentially by performing jobs inline
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        service_order.reload
        expect(service_order.state).to eq("active")
        expect(service_order.provisioning_tasks.all?(&:succeeded?)).to be true
      end

      it "transitions order from queued to provisioning to active" do
        expect(service_order.state).to eq("queued")

        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        expect(service_order.reload.state).to eq("active")
      end

      it "creates task_started and task_succeeded events for each task" do
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        task_started_events = service_order.provisioning_events.where(event_type: "task_started")
        task_succeeded_events = service_order.provisioning_events.where(event_type: "task_succeeded")

        expect(task_started_events.count).to eq(5)
        expect(task_succeeded_events.count).to eq(5)
      end

      it "creates order_succeeded event when complete" do
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        order_succeeded = service_order.provisioning_events.find_by(event_type: "order_succeeded")
        expect(order_succeeded).to be_present
        expect(order_succeeded.message).to include("completed successfully")
      end

      it "populates network allocation fields" do
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        service_order.reload
        expect(service_order.pppoe_username).to be_present
        expect(service_order.pppoe_password).to be_present
        expect(service_order.vlan_id).to be_present
        expect(service_order.network_profile).to be_present
      end

      it "generates config text" do
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        service_order.reload
        expect(service_order.config_text).to be_present
        expect(service_order.config_text).to include("pppoe-client")
        expect(service_order.config_text).to include("vlan")
      end

      it "records task result data and duration" do
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        first_task = tasks.first.reload
        expect(first_task.result_data).to be_present
        expect(first_task.duration_ms).to be_present
        expect(first_task.started_at).to be_present
        expect(first_task.finished_at).to be_present
      end
    end

    context "idempotency - re-running succeeded task" do
      let!(:tasks) { create_provisioning_tasks(service_order) }

      before do
        # Complete the first task
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end
      end

      it "does nothing when task already succeeded" do
        first_task = tasks.first.reload
        expect(first_task.succeeded?).to be true

        # Re-run the same task
        expect {
          described_class.perform_now(first_task.id)
        }.not_to change { first_task.reload.updated_at }
      end

      it "does not create duplicate events" do
        first_task = tasks.first.reload
        event_count_before = service_order.provisioning_events.count

        described_class.perform_now(first_task.id)

        expect(service_order.provisioning_events.count).to eq(event_count_before)
      end
    end

    context "failure handling - retries" do
      let!(:tasks) { create_provisioning_tasks(service_order) }
      let(:push_config_task) do
        tasks.find { |t| t.kind == "push_config" }
      end

      before do
        # Complete tasks up to push_config
        %w[validate_order allocate_network generate_config].each do |kind|
          task = tasks.find { |t| t.kind == kind }
          described_class.perform_now(task.id)
        end

        # Make device unreachable
        device.update!(simulate_unreachable: true)
      end

      it "records normalized last_error on failure" do
        expect {
          described_class.perform_now(push_config_task.id)
        }.to raise_error(Provisioning::Errors::DeviceUnreachable)

        push_config_task.reload
        expect(push_config_task.last_error).to include("DeviceUnreachable:")
        expect(push_config_task.last_error).to include("unreachable")
      end

      it "increments attempt_count on each retry" do
        3.times do
          expect {
            described_class.perform_now(push_config_task.id)
          }.to raise_error(Provisioning::Errors::DeviceUnreachable)
        end

        push_config_task.reload
        expect(push_config_task.attempt_count).to eq(3)
      end

      it "sets state to retrying when attempts < MAX" do
        expect {
          described_class.perform_now(push_config_task.id)
        }.to raise_error(Provisioning::Errors::DeviceUnreachable)

        push_config_task.reload
        expect(push_config_task.state).to eq("retrying")
      end

      it "emits task_failed event with error metadata on failure" do
        expect {
          described_class.perform_now(push_config_task.id)
        }.to raise_error(Provisioning::Errors::DeviceUnreachable)

        failed_event = service_order.provisioning_events.find_by(event_type: "task_failed")
        expect(failed_event).to be_present
        expect(failed_event.metadata["kind"]).to eq("push_config")
        expect(failed_event.metadata["error_class"]).to eq("Provisioning::Errors::DeviceUnreachable")
        expect(failed_event.metadata["error_type"]).to eq("device_unreachable")
        expect(failed_event.metadata["device_serial"]).to eq(device.serial)
      end
    end

    context "failure handling - max retries exceeded" do
      let!(:tasks) { create_provisioning_tasks(service_order) }
      let(:push_config_task) do
        tasks.find { |t| t.kind == "push_config" }
      end

      before do
        # Complete tasks up to push_config
        %w[validate_order allocate_network generate_config].each do |kind|
          task = tasks.find { |t| t.kind == kind }
          described_class.perform_now(task.id)
        end

        # Make device unreachable
        device.update!(simulate_unreachable: true)

        # Exhaust retries (MAX_ATTEMPTS - 1 times, then the final attempt)
        (Provisioning::RunTaskJob::MAX_ATTEMPTS - 1).times do
          expect {
            described_class.perform_now(push_config_task.id)
          }.to raise_error(Provisioning::Errors::DeviceUnreachable)
        end
      end

      it "marks task as failed when max attempts exceeded" do
        described_class.perform_now(push_config_task.id)

        push_config_task.reload
        expect(push_config_task.state).to eq("failed")
      end

      it "marks order as failed when task permanently fails" do
        described_class.perform_now(push_config_task.id)

        service_order.reload
        expect(service_order.state).to eq("failed")
      end

      it "emits order_failed event" do
        described_class.perform_now(push_config_task.id)

        order_failed = service_order.provisioning_events.find_by(event_type: "order_failed")
        expect(order_failed).to be_present
        expect(order_failed.message).to include("exceeded max attempts")
      end

      it "does not raise error on final failure (no more retries)" do
        expect {
          described_class.perform_now(push_config_task.id)
        }.not_to raise_error
      end
    end

    context "validation failures with custom errors" do
      let(:device_without_mac) { create(:device, mac: nil) }
      let(:invalid_order) do
        create(:service_order,
          customer: customer,
          device: device_without_mac
        ).tap { |order| order.update!(state: :queued) }
      end
      let!(:validate_task) do
        create(:provisioning_task,
          service_order: invalid_order,
          kind: "validate_order",
          state: :pending
        )
      end

      it "raises ValidationError when device MAC is missing" do
        expect {
          described_class.perform_now(validate_task.id)
        }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to include("MAC address is blank")
          expect(error.field).to eq(:device_mac)
        end
      end

      it "records normalized error in task.last_error" do
        expect {
          described_class.perform_now(validate_task.id)
        }.to raise_error(Provisioning::Errors::ValidationError)

        validate_task.reload
        expect(validate_task.last_error).to eq("ValidationError: Device MAC address is blank")
      end

      it "includes field metadata in event" do
        expect {
          described_class.perform_now(validate_task.id)
        }.to raise_error(Provisioning::Errors::ValidationError)

        failed_event = invalid_order.provisioning_events.find_by(event_type: "task_failed")
        expect(failed_event.metadata["error_type"]).to eq("validation_error")
        expect(failed_event.metadata["field"]).to eq("device_mac")
      end
    end

    context "task not found" do
      it "gracefully handles non-existent task" do
        expect {
          described_class.perform_now(999_999)
        }.not_to raise_error
      end
    end

    context "concurrent execution prevention" do
      let!(:tasks) { create_provisioning_tasks(service_order) }

      it "uses row locking to prevent concurrent execution" do
        task = tasks.first

        # This test verifies that with_lock is called
        expect_any_instance_of(ProvisioningTask).to receive(:with_lock).and_call_original

        described_class.perform_now(task.id)
      end
    end

    context "task chaining" do
      let!(:tasks) { create_provisioning_tasks(service_order) }

      it "enqueues the next pending task after success" do
        first_task = tasks.first

        expect {
          described_class.perform_now(first_task.id)
        }.to have_enqueued_job(described_class)

        # Verify the enqueued job is for the second task
        enqueued_job = ActiveJob::Base.queue_adapter.enqueued_jobs.last
        expect(enqueued_job["arguments"]).to eq([tasks[1].id])
      end

      it "does not enqueue after the last task" do
        # Complete all but the last task
        tasks[0...-1].each do |task|
          perform_enqueued_jobs do
            described_class.perform_now(task.id)
          end
        end

        clear_enqueued_jobs
        last_task = tasks.last

        expect {
          described_class.perform_now(last_task.id)
        }.not_to have_enqueued_job(described_class)
      end
    end

    context "PaperTrail integration" do
      let!(:tasks) { create_provisioning_tasks(service_order) }

      it "sets whodunnit to sidekiq:job_id format" do
        # We can't easily test PaperTrail.request.whodunnit directly,
        # but we can verify versions are created with the expected format
        perform_enqueued_jobs do
          described_class.perform_later(tasks.first.id)
        end

        # Service order state changes should create versions
        versions = service_order.versions.reload
        expect(versions).to be_present

        # Check that whodunnit follows the expected format
        versions.each do |version|
          expect(version.whodunnit).to match(/^sidekiq:/) if version.whodunnit.present?
        end
      end
    end
  end

  describe "job configuration" do
    it "is queued in the provisioning queue" do
      expect(described_class.new.queue_name).to eq("provisioning")
    end
  end
end
