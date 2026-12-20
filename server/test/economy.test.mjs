import test from "node:test";
import assert from "node:assert/strict";
import { EconomyError, InMemoryEconomy, rewardForSteps } from "../src/economy.mjs";

test("reward curve matches the game client at every boundary", () => {
  const cases = new Map([
    [-1, 0], [0, 0], [99, 0], [100, 1], [5_000, 50],
    [6_000, 55], [10_000, 75], [15_000, 85], [20_000, 95], [50_000, 95],
  ]);
  for (const [steps, expected] of cases) {
    assert.equal(rewardForSteps(steps), expected, `${steps} steps`);
  }
});

test("step sync credits only the positive cumulative difference", () => {
  const economy = new InMemoryEconomy();
  const base = {
    userId: "player-1",
    dayKey: "2030-01-01",
    timeZone: "America/New_York",
  };
  const first = economy.syncDailySteps({ ...base, reportedSteps: 5_000, idempotencyKey: "request-0001" });
  const same = economy.syncDailySteps({ ...base, reportedSteps: 5_000, idempotencyKey: "request-0002" });
  const lower = economy.syncDailySteps({ ...base, reportedSteps: 4_000, idempotencyKey: "request-0003" });
  const higher = economy.syncDailySteps({ ...base, reportedSteps: 6_000, idempotencyKey: "request-0004" });

  assert.equal(first.newCredit, 50);
  assert.equal(same.newCredit, 0);
  assert.equal(lower.newCredit, 0);
  assert.equal(higher.newCredit, 5);
  assert.equal(higher.balance, 55);
  assert.equal(economy.getLedger("player-1").length, 2);
  assert.equal(economy.getStepDay("player-1", "2030-01-01").creditedSteps, 6_000);
});

test("reusing an idempotency key replays the exact first response", () => {
  const economy = new InMemoryEconomy();
  const request = {
    userId: "player-2",
    dayKey: "2030-01-02",
    timeZone: "UTC",
    reportedSteps: 10_000,
    idempotencyKey: "stable-key-2000",
  };
  const first = economy.syncDailySteps(request);
  const replay = economy.syncDailySteps({ ...request, reportedSteps: 20_000 });

  assert.equal(first.newCredit, 75);
  assert.equal(replay.newCredit, 75);
  assert.equal(replay.balance, first.balance);
  assert.equal(replay.replayed, true);
  assert.equal(economy.getLedger("player-2").length, 1);
});

test("daily cap prevents oversized reports from breaking the economy", () => {
  const economy = new InMemoryEconomy();
  const result = economy.syncDailySteps({
    userId: "player-3",
    dayKey: "2030-01-03",
    timeZone: "Europe/London",
    reportedSteps: 1_000_000,
    idempotencyKey: "oversized-3000",
  });
  assert.equal(result.creditedSteps, 20_000);
  assert.equal(result.newCredit, 95);
});

test("invalid inputs fail with stable domain codes", () => {
  const economy = new InMemoryEconomy();
  assert.throws(
    () => economy.syncDailySteps({
      userId: "player-4",
      dayKey: "not-a-day",
      timeZone: "UTC",
      reportedSteps: 10,
      idempotencyKey: "invalid-day-key",
    }),
    (error) => error instanceof EconomyError && error.code === "INVALID_DAY",
  );
  assert.throws(
    () => economy.syncDailySteps({
      userId: "player-4",
      dayKey: "2030-01-04",
      timeZone: "Moon/Base-One",
      reportedSteps: 10,
      idempotencyKey: "invalid-zone-key",
    }),
    (error) => error instanceof EconomyError && error.code === "INVALID_TIME_ZONE",
  );
});
