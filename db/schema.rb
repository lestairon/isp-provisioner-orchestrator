# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_01_18_131500) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "customers", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email"
    t.string "name", null: false
    t.string "phone"
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_customers_on_email"
  end

  create_table "devices", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id"
    t.string "mac"
    t.string "model", null: false
    t.string "serial", null: false
    t.boolean "simulate_unreachable", default: false, null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_devices_on_customer_id"
    t.index ["model"], name: "index_devices_on_model"
    t.index ["serial"], name: "index_devices_on_serial", unique: true
    t.index ["status"], name: "index_devices_on_status"
    t.check_constraint "mac IS NULL OR mac::text ~* '^([0-9A-F]{2}:){5}[0-9A-F]{2}$'::text", name: "devices_mac_format_check"
  end

  create_table "provisioning_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event_type", null: false
    t.string "message", null: false
    t.jsonb "metadata", default: {}, null: false
    t.bigint "service_order_id", null: false
    t.index ["created_at"], name: "index_provisioning_events_on_created_at"
    t.index ["service_order_id", "created_at"], name: "index_provisioning_events_on_service_order_id_and_created_at", order: { created_at: :desc }
    t.index ["service_order_id"], name: "index_provisioning_events_on_service_order_id"
  end

  create_table "provisioning_tasks", force: :cascade do |t|
    t.integer "attempt_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.integer "duration_ms"
    t.datetime "finished_at"
    t.string "idempotency_key", null: false
    t.string "kind", null: false
    t.text "last_error"
    t.jsonb "result_data", default: {}, null: false
    t.bigint "service_order_id", null: false
    t.datetime "started_at"
    t.integer "state", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["idempotency_key"], name: "index_provisioning_tasks_on_idempotency_key", unique: true
    t.index ["service_order_id", "state"], name: "index_provisioning_tasks_on_service_order_id_and_state"
    t.index ["service_order_id"], name: "index_provisioning_tasks_on_service_order_id"
    t.index ["updated_at"], name: "index_provisioning_tasks_on_updated_at"
  end

  create_table "service_orders", force: :cascade do |t|
    t.text "config_text"
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.bigint "device_id", null: false
    t.uuid "idempotency_key", null: false
    t.jsonb "network_profile", default: {}
    t.string "plan", null: false
    t.string "pppoe_password"
    t.string "pppoe_username"
    t.string "segment", null: false
    t.integer "state", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "vlan_id"
    t.index ["customer_id"], name: "index_service_orders_on_customer_id"
    t.index ["device_id"], name: "index_service_orders_on_device_id"
    t.index ["idempotency_key"], name: "index_service_orders_on_idempotency_key", unique: true
    t.index ["state"], name: "index_service_orders_on_state"
    t.check_constraint "plan::text = ANY (ARRAY['basic_100mbps'::character varying, 'pro_300mbps'::character varying, 'enterprise_1000mbps'::character varying]::text[])", name: "service_orders_plan_check"
    t.check_constraint "segment::text = ANY (ARRAY['residential'::character varying, 'business'::character varying, 'enterprise'::character varying]::text[])", name: "service_orders_segment_check"
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "devices", "customers"
  add_foreign_key "provisioning_events", "service_orders"
  add_foreign_key "provisioning_tasks", "service_orders"
  add_foreign_key "service_orders", "customers"
  add_foreign_key "service_orders", "devices"
end
