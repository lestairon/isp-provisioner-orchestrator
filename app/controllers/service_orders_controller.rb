# frozen_string_literal: true

class ServiceOrdersController < ApplicationController
  before_action :set_service_order, only: %i[show edit update destroy provision retry_provisioning cancel_provisioning]

  def index
    @device_models = Device.order(:model).distinct.pluck(:model)
    @service_orders = ServiceOrder.includes(:customer, :device).order(created_at: :desc)

    if params[:state].present?
      @service_orders = @service_orders.where(state: params[:state])
    end

    if params[:segment].present?
      @service_orders = @service_orders.where(segment: params[:segment])
    end

    if params[:device_model].present?
      @service_orders = @service_orders.joins(:device).where(devices: { model: params[:device_model] })
    end
  end

  def show
    @versions = @service_order.versions.order(created_at: :desc).limit(10)
  end

  def new
    @service_order = ServiceOrder.new
  end

  def edit
  end

  def create
    @service_order = ServiceOrder.new(service_order_params)

    if @service_order.save
      redirect_to @service_order, notice: "Service order was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @service_order.update(service_order_params)
      redirect_to @service_order, notice: "Service order was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @service_order.destroy
    redirect_to service_orders_url, notice: "Service order was successfully deleted."
  end

  def provision
    result = Provisioning::EnqueueOrder.call(service_order: @service_order)

    if result.success
      redirect_to @service_order, notice: result.message
    else
      redirect_to @service_order, alert: result.message
    end
  end

  def retry_provisioning
    result = Provisioning::RetryOrder.call(service_order: @service_order)

    if result.success
      redirect_to @service_order, notice: result.message
    else
      redirect_to @service_order, alert: result.message
    end
  end

  def cancel_provisioning
    result = Provisioning::CancelOrder.call(service_order: @service_order)

    if result.success
      redirect_to @service_order, notice: result.message
    else
      redirect_to @service_order, alert: result.message
    end
  end

  private

  def set_service_order
    @service_order = ServiceOrder.find(params[:id])
  end

  def service_order_params
    params.require(:service_order).permit(:customer_id, :device_id, :plan, :segment)
  end
end
