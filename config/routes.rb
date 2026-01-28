require "sidekiq/web"

Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Sidekiq Web UI
  # Protected by HTTP Basic Auth when SIDEKIQ_AUTH env var is set or in production
  # See config/initializers/sidekiq.rb for authentication setup
  mount Sidekiq::Web => "/sidekiq"

  # Operations dashboard
  # Protected by HTTP Basic Auth when OPS_AUTH env var is set or in production
  get "ops" => "ops#dashboard", as: :ops_dashboard

  # Resources
  resources :customers
  resources :devices
  resources :service_orders do
    member do
      post :provision
      post :retry_provisioning
      post :cancel_provisioning
    end
  end

  # Root route
  root "pages#home"
end
