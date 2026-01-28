# frozen_string_literal: true

require "sidekiq/web"

# Sidekiq Web UI Authentication
#
# Authentication is required:
# - Always in production
# - When SIDEKIQ_AUTH env var is set
# - In development, it's optional (open if SIDEKIQ_AUTH not set)
#
# Format: SIDEKIQ_AUTH="username:password"
#
if Rails.env.production? || ENV["SIDEKIQ_AUTH"].present?
  Sidekiq::Web.use Rack::Auth::Basic do |username, password|
    expected_username, expected_password = ENV.fetch("SIDEKIQ_AUTH", ":").split(":", 2)

    # Secure comparison to prevent timing attacks
    ActiveSupport::SecurityUtils.secure_compare(username, expected_username) &&
      ActiveSupport::SecurityUtils.secure_compare(password, expected_password)
  end
end
