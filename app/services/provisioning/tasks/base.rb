# frozen_string_literal: true

module Provisioning
  module Tasks
    class Base
      class TaskError < StandardError; end

      attr_reader :task, :service_order

      def initialize(task)
        @task = task
        @service_order = task.service_order
      end

      def execute
        raise NotImplementedError, "Subclasses must implement #execute"
      end

      def self.for(task)
        class_name = task.kind.classify
        klass = "Provisioning::Tasks::#{class_name}".constantize
        klass.new(task)
      rescue NameError
        raise ArgumentError, "Unknown task kind: #{task.kind}"
      end

      protected

      def customer
        service_order.customer
      end

      def device
        service_order.device
      end
    end
  end
end
