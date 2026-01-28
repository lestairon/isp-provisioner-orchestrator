# frozen_string_literal: true

module Ops
  # Query object for top provisioning task errors.
  class TopErrorsQuery
    DEFAULT_DAYS = 7
    DEFAULT_LIMIT = 10

    attr_reader :days, :limit

    def initialize(days: DEFAULT_DAYS, limit: DEFAULT_LIMIT)
      @days = days
      @limit = limit
    end

    def call
      tasks = ProvisioningTask.arel_table

      since_time = days.days.ago

      ProvisioningTask
        .where(tasks[:state].eq(ProvisioningTask.states[:failed]))
        .where(tasks[:updated_at].gteq(since_time))
        .where(tasks[:last_error].not_eq(nil))
        .group(normalized_error_sql)
        .select(
          Arel.sql("#{normalized_error_sql} AS error_message"),
          Arel.star.count.as("occurrence_count"),
          Arel.sql(sample_kinds_sql).as("sample_kinds"),
          tasks[:updated_at].maximum.as("last_seen_at")
        )
        .order(Arel.sql("occurrence_count DESC"))
        .limit(limit)
    end

    def results
      call.map do |record|
        {
          error_message: truncate_error(record.error_message),
          full_error: record.error_message,
          occurrence_count: record.occurrence_count,
          sample_kinds: parse_sample_kinds(record.sample_kinds),
          last_seen_at: record.last_seen_at
        }
      end
    end

    def total_unique_errors
      tasks = ProvisioningTask.arel_table
      since_time = days.days.ago

      ProvisioningTask
        .where(tasks[:state].eq(ProvisioningTask.states[:failed]))
        .where(tasks[:updated_at].gteq(since_time))
        .where(tasks[:last_error].not_eq(nil))
        .distinct
        .count(Arel.sql(normalized_error_sql))
    end

    private

    # Normalize errors by the first line to group stack traces.
    def normalized_error_sql
      "COALESCE(SPLIT_PART(provisioning_tasks.last_error, E'\\n', 1), provisioning_tasks.last_error)"
    end

    def sample_kinds_sql
      "ARRAY_AGG(DISTINCT provisioning_tasks.kind)"
    end

    def truncate_error(error, max_length: 100)
      return "" if error.blank?
      error.length > max_length ? "#{error[0...max_length]}..." : error
    end

    def parse_sample_kinds(kinds_array)
      return [] if kinds_array.blank?

      # ARRAY_AGG may return a Ruby array or a raw "{a,b}" string.
      if kinds_array.is_a?(Array)
        kinds_array.compact.uniq
      else
        kinds_array.gsub(/[{}"]/, "").split(",").map(&:strip).uniq
      end
    end
  end
end
