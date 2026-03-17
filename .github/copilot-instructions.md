# Copilot Instructions

## Build, Test & Lint

All commands run from the `src/` directory.

```bash
cd src
npm install          # install dependencies
npm run lint         # ESLint check
npm run lint:fix     # auto-fix lint issues
npm test             # run full test suite with coverage (nyc + mocha)
```

Run a single test file:
```bash
cd src
npx mocha 'test/dispatcher/dispatcher.spec.js' --exit
```

Tests require `node_env=test` to be set — the test files set this via `process.env.node_env = 'test'` in `beforeEach`, which bypasses the `express-cluster` multi-process setup so a single Express app instance is used.

## Architecture

This is a Node.js/Express telemetry ingestion microservice. The data flow is:

```
HTTP POST /v1/telemetry
  → routes/index.js
  → service/telemetry-service.js (enriches event: adds did, channel, pid, mid, syncts)
  → dispatcher/dispatcher.js (selects transport based on config)
  → one of: KafkaDispatcher | DailyRotateFile | CassandraTransport | Console
```

**Two orthogonal operating modes**, controlled entirely by env vars:
- `localStorageEnabled=true` — dispatches to a local transport (kafka/file/cassandra/console)
- `telemetryProxyEnabled=true` — forwards the raw request to a remote URL (`proxyURL`)

Both can be enabled simultaneously. When both are on, events are stored locally AND proxied; proxy failures are silently logged so local storage always responds to the client.

**Dispatcher** (`src/dispatcher/dispatcher.js`) is a factory that wraps a Winston logger with a pluggable transport. It calls `transport.log(info, callback)` directly (bypassing `logger.log`) to preserve callback support, since Winston 3.x dropped callbacks on `logger.log`.

**KafkaDispatcher** (`src/dispatcher/kafka-dispatcher.js`) extends `winston-transport` and wraps `kafkajs`. It exposes legacy `producer.send(payloads, cb)` and `client.topicExists(topic, cb)` interfaces for backward-compat with tests. The `dataset` field is injected into every outgoing Kafka message from `envVariables.dataset`.

## Key Conventions

**Configuration** — all runtime config lives in `src/envVariables.js` (and root `envVariables.js`), read entirely from environment variables prefixed with `telemetry_`. There are no config files; to change behavior, set env vars.

**API response shape** — both success and error responses follow this envelope:
```json
{ "id": "api.telemetry", "ver": "1.0", "ets": 1234567890, "params": {}, "responseCode": "SUCCESS" }
```
Use `telemetryService.sendSuccess()` / `telemetryService.sendError()` helpers — do not construct raw responses.

**ESLint rules**: single quotes, 2-space indent, semicolons required (`src/.eslintrc.js`).

**Testing stack**: Mocha + Chai (`expect` style) + Sinon for spies/stubs. Test files are colocated under `src/test/` mirroring the `src/` structure. Use `sinon.spy(dispatcher.transport, 'log')` (not `dispatcher.logger.log`) when asserting on dispatched calls.

**Dispatcher type** is set via `telemetry_local_storage_type` env var: `kafka` | `file` | `cassandra` | anything else → `console` (default).

**Health check** (`GET /health`) returns 200 only if the active dispatcher's transport is healthy. For kafka, this calls `topicExists`; for console, always healthy; for file/cassandra, always returns unhealthy (not yet implemented).
