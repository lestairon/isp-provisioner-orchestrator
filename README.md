# ISP Provisioner

ISP network provisioning orchestrator built with Rails.

## What It Does

This app models an ISP service-order provisioning pipeline:

- Customers and devices are managed via CRUD UI.
- Service orders move through a multi-step provisioning workflow.
- Each task is executed asynchronously with retries and an audit trail.
- An Operations Dashboard surfaces stuck orders, failure rates, and top errors.

Design focus:

- **Idempotency**: orders and tasks can be safely retried.
- **Task orchestration**: jobs chain in order with deterministic task plans.
- **Observability**: events, audit trails, and structured logs expose outcomes.

## Local Setup

### Prerequisites

- Ruby (see `.ruby-version`)
- PostgreSQL
- Redis (for Sidekiq)
- Node/Yarn or npm (for assets)

### Install

```bash
bundle install
npm install
```

### Database

```bash
bin/rails db:create db:migrate
```

### Run the App

```bash
bin/dev
```

### Background Jobs

Sidekiq is used for provisioning jobs. Start it in another terminal:

```bash
bundle exec sidekiq
```

## Demo Walkthrough

1. Create a **Customer**.
2. Create a **Device** and optionally assign it to the customer.
3. Create a **Service Order** for the customer/device.
4. Open the service order and click **Provision**.
5. Watch the tasks and events update in real time.
6. Visit **/ops** to inspect operational metrics.

## Architecture Overview

Provisioning pipeline:

1. **Validate Order**: verify customer, device, and plan/segment data.
2. **Allocate Network**: assign VLAN + PPPoE credentials.
3. **Generate Config**: create device configuration from allocations.
4. **Push Config**: device push via `Network::DeviceClient`.
5. **Verify Connectivity**: connectivity check via `Network::DeviceClient`.

Core flow:

- `Provisioning::EnqueueOrder` creates tasks and enqueues the first job.
- `Provisioning::RunTaskJob` executes one task, records events, and chains the next.
- `Provisioning::Broadcaster` emits Turbo Stream updates.

## Key Files

- Provisioning orchestration: `app/services/provisioning/`
- Job execution: `app/jobs/provisioning/run_task_job.rb`
- Ops queries: `app/services/ops/`
- Ops dashboard UI: `app/views/ops/dashboard.html.erb`

## Configuration

| Variable | Purpose | Example |
| --- | --- | --- |
| `OPS_AUTH` | Protects `/ops` (basic auth) | `admin:secret` |
| `SIDEKIQ_AUTH` | Protects `/sidekiq` (basic auth) | `admin:secret` |

## Health Check

`GET /up` returns 200 when the app is healthy.

## Tests

```bash
bundle exec rspec
```

## Design Notes

- **Idempotency keys** are generated for orders and tasks to prevent duplicates.
- **Retries** are handled via Sidekiq with controlled max attempts.
- **Audit trail** is managed with PaperTrail for service orders and devices.
- **Device integrations** are stubbed in `Network::DeviceClient` for local development.