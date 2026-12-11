const os = require("os");
const express = require("express");

const app = express();
const PORT = Number(process.env.PORT) || 3000;

app.use(express.json());

// Handle malformed JSON payloads cleanly instead of falling through to a 500 error
app.use((err, req, res, next) => {
  if (err instanceof SyntaxError && err.status === 400 && "body" in err) {
    return res.status(400).json({
      error: "Invalid JSON payload",
      details: err.message,
    });
  }
  return next(err);
});

/**
 * ============================================================================
 * AUTHENTICATION & AUTHORIZATION ARCHITECTURE (AZURE APIM EDGE OFFLOADING)
 * ============================================================================
 *
 * 1. Why JWT authentication is NOT implemented in this Node.js service:
 *    - Cryptographic JWT verification (signature, issuer, audience, and expiry)
 *      is intentionally offloaded to Azure API Management via the inbound
 *      `<validate-jwt>` policy (see `terraform/modules/apim/policies/inbound_policy.xml.tftpl`).
 *    - Offloading authentication to the gateway edge prevents unauthenticated,
 *      expired, or tampered traffic from ever reaching the backend VM, saving
 *      compute resources and centralizing key rotation and throttling.
 *
 * 2. How fine-grained authorization (RBAC / resource ownership) works here:
 *    - Once Azure APIM validates the Bearer token, APIM can extract claims
 *      (using `<set-header>` policies) and forward trusted identity headers
 *      such as `x-user-id` and `x-user-role` to this upstream service.
 *    - Because this VM sits behind APIM (and in production should restrict
 *      inbound port 3000 to APIM/VNet traffic or mTLS/shared gateway secret),
 *      the backend can focus purely on business-level authorization:
 *        - Role-Based Access Control (RBAC): e.g., allowing `admin` vs `reader`.
 *        - Resource Ownership: e.g., ensuring `order.ownerId === req.header("x-user-id")`.
 * ============================================================================
 */

// In-memory mock dataset for the PoC (resets when process/container restarts)
let nextOrderSequence = 1006;
const orders = [
  {
    id: "ORD_1001",
    ownerId: "user-alice",
    item: "Azure APIM Workshop Seat",
    quantity: 2,
    totalAmount: 299.0,
    status: "delivered",
    createdAt: "2026-12-01T09:15:00.000Z",
  },
  {
    id: "ORD_1002",
    ownerId: "user-bob",
    item: "Cloud Load Testing Pack",
    quantity: 1,
    totalAmount: 149.5,
    status: "shipped",
    createdAt: "2026-12-03T14:22:00.000Z",
  },
  {
    id: "ORD_1003",
    ownerId: "user-alice",
    item: "Zero-Trust Gateway Blueprint",
    quantity: 3,
    totalAmount: 450.0,
    status: "processing",
    createdAt: "2026-12-06T11:05:00.000Z",
  },
  {
    id: "ORD_1004",
    ownerId: "user-charlie",
    item: "Terraform IaC Starter Kit",
    quantity: 1,
    totalAmount: 89.99,
    status: "pending",
    createdAt: "2026-12-09T17:40:00.000Z",
  },
  {
    id: "ORD_1005",
    ownerId: "user-bob",
    item: "Observability Dashboard Add-on",
    quantity: 4,
    totalAmount: 520.0,
    status: "delivered",
    createdAt: "2026-12-10T08:30:00.000Z",
  },
];

// 1. GET /health — Service liveness, host/container identity, and process uptime
app.get("/health", (req, res) => {
  res.status(200).json({
    status: "ok",
    service: "apim-poc-orders-api",
    hostname: os.hostname(),
    uptimeSeconds: Math.floor(process.uptime()),
    timestamp: new Date().toISOString(),
  });
});

// 2. GET /api/orders — List orders with optional ?status= filter
app.get("/api/orders", (req, res) => {
  const statusFilter =
    typeof req.query.status === "string" ? req.query.status.trim().toLowerCase() : "";

  const filteredOrders = statusFilter
    ? orders.filter((order) => order.status.toLowerCase() === statusFilter)
    : orders;

  res.status(200).json({
    count: filteredOrders.length,
    filter: statusFilter || null,
    orders: filteredOrders,
  });
});

// 3. GET /api/orders/:id — Fetch a single order by ID
app.get("/api/orders/:id", (req, res) => {
  const order = orders.find((entry) => entry.id === req.params.id);

  if (!order) {
    return res.status(404).json({
      error: "Order not found",
      orderId: req.params.id,
    });
  }

  /**
   * Fine-grained authorization pattern (when APIM forwards identity claims):
   *
   *   const callerId = req.header("x-user-id");
   *   const callerRole = req.header("x-user-role");
   *
   *   // Allow admins to inspect any order, while standard users can only read
   *   // orders they own:
   *   if (callerRole !== "admin" && callerId && order.ownerId !== callerId) {
   *     return res.status(403).json({
   *       error: "Forbidden: you do not have permission to view this order",
   *     });
   *   }
   *
   * Because APIM already verified the JWT signature/issuer/expiry at the edge,
   * the backend avoids duplicating crypto validation and focuses on ownership/RBAC.
   * See `GET /api/auth/check` below for an active endpoint demonstrating this check.
   */

  return res.status(200).json({ order });
});

// 3b. GET /api/auth/check — Dedicated endpoint to test RBAC and order ownership checks
app.get("/api/auth/check", (req, res) => {
  const callerId = req.header("x-user-id");
  const callerRole = req.header("x-user-role");
  const requestedOrderId =
    typeof req.query.orderId === "string" ? req.query.orderId.trim() : "";

  console.log(
    `Auth check -> Caller ID: ${callerId}, Caller Role: ${callerRole}, Order ID: ${requestedOrderId || "N/A"}`
  );

  if (!callerId || !callerRole) {
    return res.status(400).json({
      error: "Missing required identity headers",
      details: "Ensure x-user-id and x-user-role headers are present in the request.",
    });
  }

  const allowedRoles = new Set(["admin", "reader", "user"]);
  if (!allowedRoles.has(callerRole)) {
    return res.status(403).json({
      authorized: false,
      error: "Forbidden: unrecognized or unauthorized role",
      callerId,
      callerRole,
    });
  }

  if (requestedOrderId) {
    const order = orders.find((entry) => entry.id === requestedOrderId);
    if (!order) {
      return res.status(404).json({
        error: "Order not found",
        orderId: requestedOrderId,
      });
    }

    if (callerRole !== "admin" && order.ownerId !== callerId) {
      return res.status(403).json({
        authorized: false,
        error: "Forbidden: you do not have permission to view this order",
        callerId,
        callerRole,
        orderId: order.id,
      });
    }

    return res.status(200).json({
      authorized: true,
      accessReason: callerRole === "admin" ? "admin_role" : "resource_owner",
      callerId,
      callerRole,
      orderId: order.id,
    });
  }

  return res.status(200).json({
    authorized: true,
    accessReason: "valid_role",
    callerId,
    callerRole,
  });
});

// 4. POST /api/orders — Validate input payload and create a new order
app.post("/api/orders", (req, res) => {
  const { item, quantity, totalAmount } = req.body || {};
  const validationErrors = [];

  if (typeof item !== "string" || item.trim().length === 0) {
    validationErrors.push("item must be a non-empty string");
  }
  if (!Number.isInteger(quantity) || quantity <= 0) {
    validationErrors.push("quantity must be a positive integer");
  }
  if (typeof totalAmount !== "number" || !Number.isFinite(totalAmount) || totalAmount <= 0) {
    validationErrors.push("totalAmount must be a positive finite number");
  }

  if (validationErrors.length > 0) {
    return res.status(400).json({
      error: "Validation failed",
      details: validationErrors,
    });
  }

  const newOrder = {
    id: `ORD_${nextOrderSequence++}`,
    ownerId: req.header("x-user-id") || "user-poc",
    item: item.trim(),
    quantity,
    totalAmount: Number(totalAmount.toFixed(2)),
    status: "pending",
    createdAt: new Date().toISOString(),
  };

  orders.push(newOrder);

  return res.status(201).json({ order: newOrder });
});

// 5. GET /api/analytics/summary — Aggregated order counts and revenue (burst test target)
app.get("/api/analytics/summary", (req, res) => {
  const ordersByStatus = {};
  let totalRevenue = 0;

  for (const order of orders) {
    ordersByStatus[order.status] = (ordersByStatus[order.status] || 0) + 1;
    totalRevenue += order.totalAmount;
  }

  const totalOrders = orders.length;
  const roundedRevenue = Number(totalRevenue.toFixed(2));

  res.status(200).json({
    totalOrders,
    totalRevenue: roundedRevenue,
    averageOrderValue: totalOrders > 0 ? Number((roundedRevenue / totalOrders).toFixed(2)) : 0,
    ordersByStatus,
    generatedAt: new Date().toISOString(),
  });
});

// Start server only when executed directly (allows importing `app` in tests if needed)
if (require.main === module) {
  const server = app.listen(PORT, "0.0.0.0", () => {
    console.log(`Orders & Analytics API listening on http://0.0.0.0:${PORT}`);
  });

  const shutdown = (signal) => {
    console.log(`Received ${signal}, shutting down gracefully...`);
    server.close(() => process.exit(0));
  };

  process.on("SIGTERM", () => shutdown("SIGTERM"));
  process.on("SIGINT", () => shutdown("SIGINT"));
}

module.exports = { app };
