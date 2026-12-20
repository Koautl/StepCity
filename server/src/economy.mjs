export const MAX_REWARDABLE_STEPS = 20_000;

export function rewardForSteps(reportedSteps) {
  const eligible = Math.max(0, Math.min(MAX_REWARDABLE_STEPS, Math.trunc(reportedSteps)));
  const firstBand = Math.min(eligible, 5_000);
  const secondBand = Math.min(Math.max(eligible - 5_000, 0), 5_000);
  const thirdBand = Math.min(Math.max(eligible - 10_000, 0), 10_000);
  return Math.floor(firstBand / 100)
    + Math.floor(secondBand / 200)
    + Math.floor(thirdBand / 500);
}

export class EconomyError extends Error {
  constructor(code, message, status = 400) {
    super(message);
    this.name = "EconomyError";
    this.code = code;
    this.status = status;
  }
}

/**
 * Dependency-free development repository. It mirrors the production SQL
 * transaction contract, but intentionally does not survive a server restart.
 */
export class InMemoryEconomy {
  #wallets = new Map();
  #stepDays = new Map();
  #idempotency = new Map();
  #ledger = [];

  constructor({ startingStrides = 0 } = {}) {
    this.startingStrides = startingStrides;
  }

  getWallet(userId) {
    this.#assertUserId(userId);
    return {
      userId,
      strides: this.#wallets.get(userId) ?? this.startingStrides,
    };
  }

  getLedger(userId) {
    this.#assertUserId(userId);
    return this.#ledger.filter((entry) => entry.userId === userId).map((entry) => ({ ...entry }));
  }

  getStepDay(userId, dayKey) {
    const record = this.#stepDays.get(`${userId}:${dayKey}`);
    return record ? { ...record } : null;
  }

  syncDailySteps({ userId, dayKey, timeZone, reportedSteps, idempotencyKey }) {
    this.#assertUserId(userId);
    this.#assertDayKey(dayKey);
    this.#assertTimeZone(timeZone);
    this.#assertIdempotencyKey(idempotencyKey);
    if (!Number.isSafeInteger(reportedSteps) || reportedSteps < 0) {
      throw new EconomyError("INVALID_STEPS", "reportedSteps must be a nonnegative integer");
    }

    const requestKey = `${userId}:${idempotencyKey}`;
    const priorResponse = this.#idempotency.get(requestKey);
    if (priorResponse) {
      return { ...priorResponse, replayed: true };
    }

    const dayRecordKey = `${userId}:${dayKey}`;
    const previous = this.#stepDays.get(dayRecordKey) ?? {
      userId,
      dayKey,
      timeZone,
      reportedSteps: 0,
      creditedSteps: 0,
      stridesCredited: 0,
    };
    const eligibleSteps = Math.min(reportedSteps, MAX_REWARDABLE_STEPS);
    const creditedSteps = Math.max(previous.creditedSteps, eligibleSteps);
    const newCredit = Math.max(
      0,
      rewardForSteps(creditedSteps) - rewardForSteps(previous.creditedSteps),
    );
    const currentBalance = this.#wallets.get(userId) ?? this.startingStrides;
    const balance = currentBalance + newCredit;

    const nextRecord = {
      ...previous,
      timeZone,
      reportedSteps: Math.max(previous.reportedSteps, reportedSteps),
      creditedSteps,
      stridesCredited: previous.stridesCredited + newCredit,
      updatedAt: new Date().toISOString(),
    };
    this.#stepDays.set(dayRecordKey, nextRecord);
    this.#wallets.set(userId, balance);

    if (newCredit > 0) {
      this.#ledger.push({
        id: `ledger_${this.#ledger.length + 1}`,
        userId,
        currency: "strides",
        delta: newCredit,
        reason: "daily_steps",
        referenceId: dayKey,
        idempotencyKey,
        createdAt: new Date().toISOString(),
      });
    }

    const response = {
      userId,
      dayKey,
      reportedSteps,
      creditedSteps,
      newCredit,
      balance,
      replayed: false,
    };
    this.#idempotency.set(requestKey, response);
    return { ...response };
  }

  #assertUserId(value) {
    if (typeof value !== "string" || value.length < 3 || value.length > 128) {
      throw new EconomyError("INVALID_USER", "A valid user identity is required", 401);
    }
  }

  #assertDayKey(value) {
    if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
      throw new EconomyError("INVALID_DAY", "dayKey must use YYYY-MM-DD");
    }
    const parsed = new Date(`${value}T00:00:00Z`);
    if (Number.isNaN(parsed.valueOf()) || parsed.toISOString().slice(0, 10) !== value) {
      throw new EconomyError("INVALID_DAY", "dayKey is not a real calendar date");
    }
  }

  #assertTimeZone(value) {
    if (typeof value !== "string" || value.length < 1 || value.length > 64) {
      throw new EconomyError("INVALID_TIME_ZONE", "A time-zone ID is required");
    }
    try {
      new Intl.DateTimeFormat("en-US", { timeZone: value }).format();
    } catch {
      throw new EconomyError("INVALID_TIME_ZONE", "timeZone must be a valid IANA ID");
    }
  }

  #assertIdempotencyKey(value) {
    if (typeof value !== "string" || value.length < 8 || value.length > 128) {
      throw new EconomyError("INVALID_IDEMPOTENCY_KEY", "A stable idempotency key is required");
    }
  }
}

