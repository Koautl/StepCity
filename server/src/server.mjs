import { createServer } from "node:http";
import { pathToFileURL } from "node:url";
import { EconomyError, InMemoryEconomy } from "./economy.mjs";

export function createStepCityServer({ economy = new InMemoryEconomy() } = {}) {
  return createServer(async (request, response) => {
  try {
    setCommonHeaders(response);
    if (request.method === "OPTIONS") {
      response.writeHead(204);
      response.end();
      return;
    }

    const url = new URL(request.url ?? "/", `http://${request.headers.host ?? "localhost"}`);
    if (request.method === "GET" && url.pathname === "/health") {
      sendJson(response, 200, { ok: true, service: "stepcity-development-server" });
      return;
    }

    const userId = request.headers["x-player-id"];
    if (typeof userId !== "string") {
      throw new EconomyError("UNAUTHENTICATED", "x-player-id is required in development", 401);
    }

    if (request.method === "GET" && url.pathname === "/v1/wallet") {
      sendJson(response, 200, economy.getWallet(userId));
      return;
    }

    if (request.method === "GET" && url.pathname === "/v1/ledger") {
      sendJson(response, 200, { entries: economy.getLedger(userId) });
      return;
    }

    if (request.method === "POST" && url.pathname === "/v1/step-days/sync") {
      const body = await readJson(request);
      const result = economy.syncDailySteps({
        userId,
        dayKey: body.dayKey,
        timeZone: body.timeZone,
        reportedSteps: body.reportedSteps,
        idempotencyKey: request.headers["idempotency-key"] ?? body.idempotencyKey,
      });
      sendJson(response, 200, result);
      return;
    }

    sendJson(response, 404, { error: { code: "NOT_FOUND", message: "Route not found" } });
  } catch (error) {
    if (error instanceof EconomyError) {
      sendJson(response, error.status, { error: { code: error.code, message: error.message } });
      return;
    }
    if (error instanceof SyntaxError) {
      sendJson(response, 400, { error: { code: "INVALID_JSON", message: "Request body must be valid JSON" } });
      return;
    }
    console.error(error);
    sendJson(response, 500, { error: { code: "INTERNAL", message: "Unexpected server error" } });
  }
  });
}

export function startStepCityServer({ port = Number.parseInt(process.env.PORT ?? "8787", 10) } = {}) {
  const server = createStepCityServer();
  server.listen(port, "127.0.0.1", () => {
    console.log(`StepCity development server listening on http://127.0.0.1:${port}`);
  });
  return server;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  startStepCityServer();
}

function setCommonHeaders(response) {
  response.setHeader("content-type", "application/json; charset=utf-8");
  response.setHeader("cache-control", "no-store");
  response.setHeader("access-control-allow-origin", "*");
  response.setHeader("access-control-allow-headers", "content-type,x-player-id,idempotency-key");
  response.setHeader("access-control-allow-methods", "GET,POST,OPTIONS");
}

function sendJson(response, status, value) {
  if (response.writableEnded) return;
  response.writeHead(status);
  response.end(JSON.stringify(value));
}

async function readJson(request) {
  const chunks = [];
  let total = 0;
  for await (const chunk of request) {
    total += chunk.length;
    if (total > 64 * 1024) {
      throw new EconomyError("BODY_TOO_LARGE", "Request body exceeds 64 KiB", 413);
    }
    chunks.push(chunk);
  }
  if (chunks.length === 0) return {};
  return JSON.parse(Buffer.concat(chunks).toString("utf8"));
}
