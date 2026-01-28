module ApplicationHelper
  def status_badge_class(status)
    case status.to_s
    when "inventory"
      "bg-gray-200 text-gray-700"
    when "assigned"
      "bg-yellow-200 text-yellow-800"
    when "active"
      "bg-green-200 text-green-800"
    when "retired"
      "bg-red-200 text-red-800"
    else
      "bg-gray-200 text-gray-700"
    end
  end

  def state_badge_class(state)
    case state.to_s
    when "draft"
      "bg-gray-200 text-gray-700"
    when "queued"
      "bg-blue-200 text-blue-800"
    when "provisioning"
      "bg-yellow-200 text-yellow-800"
    when "active"
      "bg-green-200 text-green-800"
    when "failed"
      "bg-red-200 text-red-800"
    when "cancelled"
      "bg-gray-200 text-gray-700"
    else
      "bg-gray-200 text-gray-700"
    end
  end

  def version_event_badge_class(event)
    case event.to_s
    when "create"
      "bg-green-200 text-green-800"
    when "update"
      "bg-blue-200 text-blue-800"
    when "destroy"
      "bg-red-200 text-red-800"
    else
      "bg-gray-200 text-gray-700"
    end
  end

  def task_state_badge_class(state)
    case state.to_s
    when "pending"
      "bg-gray-200 text-gray-700"
    when "running"
      "bg-blue-200 text-blue-800"
    when "succeeded"
      "bg-green-200 text-green-800"
    when "failed"
      "bg-red-200 text-red-800"
    when "retrying"
      "bg-yellow-200 text-yellow-800"
    when "cancelled"
      "bg-gray-200 text-gray-700"
    else
      "bg-gray-200 text-gray-700"
    end
  end

  def event_type_badge_class(event_type)
    case event_type.to_s
    when "order_queued"
      "bg-blue-200 text-blue-800"
    when "order_succeeded"
      "bg-green-200 text-green-800"
    when "order_failed"
      "bg-red-200 text-red-800"
    when "order_retry"
      "bg-yellow-200 text-yellow-800"
    when "order_cancelled"
      "bg-gray-200 text-gray-700"
    when "task_created"
      "bg-gray-200 text-gray-700"
    when "task_started"
      "bg-yellow-200 text-yellow-800"
    when "task_succeeded"
      "bg-green-200 text-green-800"
    when "task_failed"
      "bg-red-200 text-red-800"
    else
      "bg-gray-200 text-gray-700"
    end
  end
end
