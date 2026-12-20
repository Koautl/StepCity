# StepCity server foundation

This folder contains two complementary pieces:

- A dependency-free in-memory development API that can be run immediately.
- A PostgreSQL production schema and atomic `sync_daily_steps` transaction.

The development API is not a production database. It exists so the Godot client can integrate against a stable HTTP contract before managed PostgreSQL and authentication are connected.

## Run

```bash
cd server
npm test
npm start
```

The server listens on `http://127.0.0.1:8787` by default.

```bash
curl http://127.0.0.1:8787/health

curl -X POST http://127.0.0.1:8787/v1/step-days/sync \
  -H 'content-type: application/json' \
  -H 'x-player-id: demo-player' \
  -H 'idempotency-key: 30f00953-demo-request' \
  -d '{"dayKey":"2030-01-01","timeZone":"America/New_York","reportedSteps":6000}'
```

`x-player-id` is a development-only stand-in. Replace it with validated managed-auth tokens before exposing the service to any network.

## Invariants already implemented

- A 20,000-step reward cap.
- The same tier curve as the Godot client.
- Positive cumulative differences only.
- Stable idempotency responses.
- A daily credited watermark.
- An append-only reward ledger.
- Input and IANA time-zone validation in the development service.
- Row locks and one database transaction in the PostgreSQL function.

The next server milestone is to connect an actual PostgreSQL driver and managed authentication, then add catalog-versioned building purchases and city snapshots.

