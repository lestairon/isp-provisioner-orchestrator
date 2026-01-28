# frozen_string_literal: true

class ApplicationJob < ActiveJob::Base
  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError

  # Set up PaperTrail whodunnit for audit trail in background jobs
  # Note: We only set whodunnit, not controller_info, because the versions table
  # doesn't have the custom columns needed for controller_info.
  # The job_id is encoded in whodunnit for traceability.
  around_perform :set_paper_trail_whodunnit

  private

  def set_paper_trail_whodunnit
    PaperTrail.request(whodunnit: "sidekiq:#{job_id}") do
      yield
    end
  end
end
