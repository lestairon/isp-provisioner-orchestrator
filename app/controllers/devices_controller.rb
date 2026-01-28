# frozen_string_literal: true

class DevicesController < ApplicationController
  before_action :set_device, only: %i[show edit update destroy]

  def index
    @device_models = Device.order(:model).distinct.pluck(:model)
    @devices = Device.includes(:customer).order(created_at: :desc)

    if params[:status].present?
      @devices = @devices.where(status: params[:status])
    end

    if params[:model].present?
      @devices = @devices.where(model: params[:model])
    end
  end

  def show
  end

  def new
    @device = Device.new
  end

  def edit
  end

  def create
    @device = Device.new(device_params)

    if @device.save
      redirect_to @device, notice: "Device was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @device.update(device_params)
      redirect_to @device, notice: "Device was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @device.destroy
    redirect_to devices_url, notice: "Device was successfully deleted."
  end

  private

  def set_device
    @device = Device.find(params[:id])
  end

  def device_params
    params.require(:device).permit(:serial, :model, :mac, :status, :customer_id)
  end
end
