# frozen_string_literal: true

module Ops
  # Aggregates average task durations by kind.
  class TaskDurationQuery
    def call
      ProvisioningTask
        .where.not(duration_ms: nil)
        .group(:kind)
        .select(
          :kind,
          Arel.sql("AVG(duration_ms) AS avg_duration_ms"),
          Arel.sql("COUNT(*) AS sample_count")
        )
        .order(Arel.sql("avg_duration_ms DESC"))
    end

    def results
      call.map do |record|
        {
          kind: record.kind,
          avg_duration_ms: record.avg_duration_ms.to_f.round(1),
          sample_count: record.sample_count.to_i
        }
      end
    end
  end
end
