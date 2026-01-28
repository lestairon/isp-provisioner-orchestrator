# frozen_string_literal: true

class Customer < ApplicationRecord
  has_paper_trail

  has_many :devices, dependent: :nullify
  has_many :service_orders, dependent: :restrict_with_error

  validates :name, presence: true
end
