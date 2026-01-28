# frozen_string_literal: true

module Provisioning
  class TaskPlan
    ORDERED_KINDS = %w[
      validate_order
      allocate_network
      generate_config
      push_config
      verify_connectivity
    ].freeze

    def self.call
      ORDERED_KINDS.dup
    end
  end
end
