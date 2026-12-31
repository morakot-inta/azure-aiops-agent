import { app, HttpRequest, HttpResponseInit, InvocationContext } from "@azure/functions";

// Synthetic telemetry so the PoC has something interesting to find.
// This app is the solution-neutral log source: both the Foundry log-agent and the
// OpenCode hosted-agent comparison query the same workspace these logs land in.
// Hit this endpoint a few times, wait ~2-5 minutes for ingestion, then ask about errors.
export async function demoLogs(req: HttpRequest, context: InvocationContext): Promise<HttpResponseInit> {
  const orderId = Math.floor(Math.random() * 90000) + 10000;

  context.log(`order-service: order ${orderId} accepted, payment authorized`);
  context.log(`inventory-service: reserved 2 items for order ${orderId}`);
  context.warn(`payment-service: gateway latency 1240ms for order ${orderId} (threshold 800ms)`);
  context.error(`OrderTimeout: order-service did not respond within 5000ms (orderId=${orderId}, retry=2)`);
  context.error(`PaymentDeclined: issuer bank declined card for order ${orderId} (code=do_not_honor)`);

  return {
    jsonBody: { emitted: 5, orderId, note: "logs land in App Insights -> Log Analytics within a few minutes" },
  };
}

app.http("demo_logs", {
  methods: ["GET", "POST"],
  route: "demo-logs",
  authLevel: "function",
  handler: demoLogs,
});
