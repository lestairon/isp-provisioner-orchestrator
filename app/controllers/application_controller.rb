# frozen_string_literal: true

class ApplicationController < ActionController::Base
  allow_browser versions: :modern

  stale_when_importmap_changes

  before_action :set_paper_trail_whodunnit

  around_action :tag_logs_with_request_id

  private

  def set_paper_trail_whodunnit
    PaperTrail.request.whodunnit = "web:#{request.request_id}"
  end

  def tag_logs_with_request_id
    Rails.logger.tagged("request_id:#{request.request_id}") do
      yield
    end
  end
end
