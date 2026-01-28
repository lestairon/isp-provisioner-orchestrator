# frozen_string_literal: true

module Provisioning
  class Broadcaster
    class << self
      include ActionView::RecordIdentifier

      def broadcast_all(service_order, event: nil)
        broadcast_status(service_order)
        broadcast_tasks(service_order)
        broadcast_event(event) if event
      end

      def broadcast_status(service_order)
        Turbo::StreamsChannel.broadcast_replace_to(
          stream_name(service_order),
          target: dom_id(service_order, :status),
          partial: "service_orders/status",
          locals: { service_order: service_order }
        )
      end

      def broadcast_tasks(service_order)
        Turbo::StreamsChannel.broadcast_replace_to(
          stream_name(service_order),
          target: dom_id(service_order, :tasks),
          partial: "service_orders/tasks",
          locals: { service_order: service_order }
        )
      end

      def broadcast_events(service_order)
        Turbo::StreamsChannel.broadcast_replace_to(
          stream_name(service_order),
          target: dom_id(service_order, :events),
          partial: "service_orders/events",
          locals: { service_order: service_order }
        )
      end

      def broadcast_event(event)
        service_order = event.service_order

        if service_order.provisioning_events.count == 1
          broadcast_events(service_order)
        else
          Turbo::StreamsChannel.broadcast_prepend_to(
            stream_name(service_order),
            target: dom_id(service_order, :events_list),
            partial: "service_orders/event",
            locals: { event: event }
          )
        end
      end

      private

      def stream_name(service_order)
        dom_id(service_order, :provisioning)
      end
    end
  end
end
