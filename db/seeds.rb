# Seed data for demo and local development.

def create_customer(name, email, phone)
  Customer.find_or_create_by!(email: email) do |customer|
    customer.name = name
    customer.phone = phone
  end
end

def create_device(serial, model, mac, status:, customer: nil)
  Device.find_or_create_by!(serial: serial) do |device|
    device.model = model
    device.mac = mac
    device.status = status
    device.customer = customer
  end
end

def transition_order(order, state)
  order.update!(state: state)
end

def seed_tasks(order, state_map:, error_message: nil)
  return if order.provisioning_tasks.any?

  Provisioning::TaskPlan.call.each_with_index do |kind, index|
    task_state = state_map.fetch(kind, :pending)
    task = order.provisioning_tasks.create!(
      kind: kind,
      state: task_state,
      attempt_count: task_state == :succeeded ? 1 : 0,
      idempotency_key: "#{order.idempotency_key}:task:#{index}:#{kind}",
      started_at: task_state == :succeeded ? 10.minutes.ago : nil,
      finished_at: task_state == :succeeded ? 9.minutes.ago : nil,
      duration_ms: task_state == :succeeded ? 500 : nil,
      result_data: task_state == :succeeded ? { "seed" => true, "kind" => kind } : {}
    )

    if task_state == :failed
      task.update!(
        last_error: error_message || "Injected seed failure",
        finished_at: Time.current,
        duration_ms: 700,
        result_data: { "error" => error_message || "Injected seed failure" }
      )
    end
  end
end

def seed_events(order, events)
  return if order.provisioning_events.any?

  events.each do |event_type, message|
    order.provisioning_events.create!(event_type: event_type, message: message)
  end
end

customer_harbor = create_customer("Harbor Fiber", "ops@harborfiber.example", "555-0100")
customer_summit = create_customer("Summit Broadband", "noc@summitbroadband.example", "555-0110")
customer_juniper = create_customer("Juniper Valley ISP", "support@junipervalley.example", "555-0120")

device_1 = create_device("HARB-ONT-001", "HF-1000", "AA:BB:CC:DD:EE:01", status: :active, customer: customer_harbor)
device_2 = create_device("HARB-ONT-002", "HF-1000", "AA:BB:CC:DD:EE:02", status: :assigned, customer: customer_harbor)
device_3 = create_device("SUMM-ROUT-100", "EdgeCore-200", "AA:BB:CC:DD:EE:03", status: :inventory, customer: customer_summit)
device_4 = create_device("JUNI-ONT-777", "JV-500", "AA:BB:CC:DD:EE:04", status: :inventory, customer: customer_juniper)

active_order = ServiceOrder.find_or_create_by!(idempotency_key: "11111111-1111-1111-1111-111111111111") do |order|
  order.customer = customer_harbor
  order.device = device_1
  order.plan = "basic_100mbps"
  order.segment = "residential"
end
transition_order(active_order, :queued) if active_order.draft?
transition_order(active_order, :provisioning) if active_order.queued?
transition_order(active_order, :active) if active_order.provisioning?
seed_tasks(active_order, state_map: Provisioning::TaskPlan.call.index_with { :succeeded })
seed_events(active_order, [
  ["order_queued", "Service order queued for provisioning."],
  ["order_succeeded", "Order provisioning completed successfully. Service is now active."]
])

failed_order = ServiceOrder.find_or_create_by!(idempotency_key: "22222222-2222-2222-2222-222222222222") do |order|
  order.customer = customer_summit
  order.device = device_3
  order.plan = "pro_300mbps"
  order.segment = "business"
end
transition_order(failed_order, :queued) if failed_order.draft?
transition_order(failed_order, :provisioning) if failed_order.queued?
transition_order(failed_order, :failed) if failed_order.provisioning?
seed_tasks(
  failed_order,
  state_map: {
    "validate_order" => :succeeded,
    "allocate_network" => :succeeded,
    "generate_config" => :succeeded,
    "push_config" => :failed
  },
  error_message: "Device unreachable: injected seed failure"
)
seed_events(failed_order, [
  ["order_queued", "Service order queued for provisioning."],
  ["task_failed", "Task 'Push config' failed: Device unreachable"],
  ["order_failed", "Order failed: task 'Push config' exceeded max attempts (5)."]
])

stuck_order = ServiceOrder.find_or_create_by!(idempotency_key: "33333333-3333-3333-3333-333333333333") do |order|
  order.customer = customer_juniper
  order.device = device_4
  order.plan = "enterprise_1000mbps"
  order.segment = "enterprise"
end
transition_order(stuck_order, :queued) if stuck_order.draft?
transition_order(stuck_order, :provisioning) if stuck_order.queued?
seed_tasks(
  stuck_order,
  state_map: {
    "validate_order" => :succeeded,
    "allocate_network" => :succeeded,
    "generate_config" => :succeeded,
    "push_config" => :running
  }
)

stuck_task = stuck_order.provisioning_tasks.find_by(kind: "push_config")
stuck_task&.update_column(:updated_at, 20.minutes.ago)

seed_events(stuck_order, [
  ["order_queued", "Service order queued for provisioning."],
  ["task_started", "Task 'Push config' started (attempt 1)."]
])
