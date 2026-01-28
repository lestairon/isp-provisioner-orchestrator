# frozen_string_literal: true

# Ops dashboard controller.
# Basic auth is enabled when OPS_AUTH is set or in production.
class OpsController < ApplicationController
  include ActionController::HttpAuthentication::Basic::ControllerMethods

  before_action :authenticate_ops!, if: :require_authentication?

  def dashboard
    @stuck_threshold_minutes = params[:stuck_threshold]&.to_i || 10
    @failure_hours = params[:failure_hours]&.to_i || 24
    @error_days = params[:error_days]&.to_i || 7

    # Execute queries
    @stuck_orders = ::Ops::StuckOrdersQuery.new(threshold_minutes: @stuck_threshold_minutes).results
    @failure_rates = ::Ops::FailureRateQuery.new(hours: @failure_hours).results
    @failure_summary = ::Ops::FailureRateQuery.new(hours: @failure_hours).summary
    @top_errors = ::Ops::TopErrorsQuery.new(days: @error_days).results
    @total_unique_errors = ::Ops::TopErrorsQuery.new(days: @error_days).total_unique_errors
    @task_duration_stats = ::Ops::TaskDurationQuery.new.results
    @order_duration_summary = ::Ops::OrderDurationQuery.new.summary

    # Additional stats for the dashboard header
    @stats = {
      total_orders: ServiceOrder.count,
      provisioning_orders: ServiceOrder.where(state: :provisioning).count,
      failed_orders: ServiceOrder.where(state: :failed).count,
      active_orders: ServiceOrder.where(state: :active).count
    }
  end

  private

  def require_authentication?
    # Require auth in production or when OPS_AUTH is explicitly set
    Rails.env.production? || ENV["OPS_AUTH"].present?
  end

  def authenticate_ops!
    authenticate_or_request_with_http_basic("Operations Dashboard") do |username, password|
      valid_credentials?(username, password)
    end
  end

  def valid_credentials?(username, password)
    return false unless ENV["OPS_AUTH"].present?

    expected_username, expected_password = ENV["OPS_AUTH"].split(":", 2)
    return false unless expected_username.present? && expected_password.present?

    # Use secure comparison to prevent timing attacks
    ActiveSupport::SecurityUtils.secure_compare(username, expected_username) &&
      ActiveSupport::SecurityUtils.secure_compare(password, expected_password)
  end
end
