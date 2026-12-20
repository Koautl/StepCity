import test from "node:test";
import assert from "node:assert/strict";
import { once } from "node:events";
import { createStepCityServer } from "../src/server.mjs";

test("HTTP API health, sync, replay, wallet, and validation flow", async (context) => {
  const server = createStepCityServer();
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  context.after(() => new Promise((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  }));

  const address = server.address();
  assert.equal(typeof address, "object");
  const baseUrl = `http://127.0.0.1:${address.port}`;

  const health = await fetch(`${baseUrl}/health`);
  assert.equal(health.status, 200);
  assert.deepEqual(await health.json(), { ok: true, service: "stepcity-development-server" });

  const headers = {
    "content-type": "application/json",
    "x-player-id": "integration-player",
    "idempotency-key": "integration-request-0001",
  };
  const body = JSON.stringify({
    dayKey: "2030-02-01",
    timeZone: "America/New_York",
    reportedSteps: 6_000,
  });
  const sync = await fetch(`${baseUrl}/v1/step-days/sync`, { method: "POST", headers, body });
  assert.equal(sync.status, 200);
  const firstResult = await sync.json();
  assert.equal(firstResult.newCredit, 55);
  assert.equal(firstResult.balance, 55);
  assert.equal(firstResult.replayed, false);

  const replay = await fetch(`${baseUrl}/v1/step-days/sync`, { method: "POST", headers, body });
  assert.equal(replay.status, 200);
  assert.equal((await replay.json()).replayed, true);

  const wallet = await fetch(`${baseUrl}/v1/wallet`, {
    headers: { "x-player-id": "integration-player" },
  });
  assert.equal(wallet.status, 200);
  assert.equal((await wallet.json()).strides, 55);

  const unauthenticated = await fetch(`${baseUrl}/v1/wallet`);
  assert.equal(unauthenticated.status, 401);
  assert.equal((await unauthenticated.json()).error.code, "UNAUTHENTICATED");
});

