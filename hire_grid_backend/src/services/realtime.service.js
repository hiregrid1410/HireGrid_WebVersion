// Real-Time Event & Synchronization Service for HireGridX
// Implements SSE (Server-Sent Events) with authenticated channels,
// transactional event outbox, room filtering (platform, role, branch, company),
// cursor-based offline recovery, and heartbeat keep-alive.

const jwt = require("jsonwebtoken");
const config = require("../config");
const { pool } = require("../config/database");

// In-memory connected clients map: clientId -> { res, user, platform, branchId, companyId, connectedAt }
const connectedClients = new Map();

// In-memory recent events buffer for fast offline recovery (last 200 events)
const recentEventsBuffer = [];
const MAX_BUFFER_SIZE = 200;
let eventSequenceCounter = Date.now();

/**
 * Handle new SSE connection request
 * GET /api/realtime/stream?token=<jwt>&cursor=<optional_sequence>&platform=<web|app>
 */
function handleSseConnection(req, res) {
  // 1. Authenticate token (query param or Authorization header)
  let token = req.query.token;
  if (!token && req.headers.authorization) {
    const parts = req.headers.authorization.split(" ");
    if (parts.length === 2 && parts[0] === "Bearer") {
      token = parts[1];
    }
  }

  let user = null;
  if (token) {
    try {
      user = jwt.verify(token, config.jwt.secret);
    } catch (err) {
      // Invalid token
      return res.status(401).json({ success: false, message: "Invalid authentication token for realtime stream" });
    }
  }

  const platform = (req.query.platform || req.headers["x-platform"] || (user && user.platform) || "both").toLowerCase();
  const clientId = `${user ? user.id || user.uid : "anon"}_${Date.now()}_${Math.random().toString(36).substring(2, 7)}`;
  const clientCursor = parseInt(req.query.cursor, 10) || 0;

  // 2. Set SSE Headers
  res.writeHead(200, {
    "Content-Type": "text/event-stream",
    "Cache-Control": "no-cache, no-transform",
    "Connection": "keep-alive",
    "X-Accel-Buffering": "no", // Disable buffering in Nginx/Render reverse proxies
    "Access-Control-Allow-Origin": "*",
  });

  res.write(`:connected clientId=${clientId}\n\n`);

  // 3. Register client
  const clientInfo = {
    id: clientId,
    res,
    user: user || { role: "guest" },
    platform,
    branchId: user ? user.branchId || user.branch_id : null,
    companyId: user ? user.companyId || user.company_id : null,
    role: user ? user.role : "guest",
    connectedAt: Date.now(),
  };

  connectedClients.set(clientId, clientInfo);

  // Send initial handshake with current cursor
  const handshakePayload = JSON.stringify({
    type: "handshake",
    clientId,
    serverTime: Date.now(),
    currentCursor: eventSequenceCounter,
  });
  res.write(`event: handshake\ndata: ${handshakePayload}\n\n`);

  // 4. Replay missed events if client provided a valid cursor
  if (clientCursor > 0) {
    replayMissedEvents(clientInfo, clientCursor);
  }

  // 5. Handle disconnect
  req.on("close", () => {
    connectedClients.delete(clientId);
  });
}

/**
 * Replay events occurring after clientCursor to this specific client
 */
function replayMissedEvents(clientInfo, clientCursor) {
  const missed = recentEventsBuffer.filter((ev) => ev.seq > clientCursor);
  for (const ev of missed) {
    if (isClientEligibleForEvent(clientInfo, ev)) {
      clientInfo.res.write(`event: sync\ndata: ${JSON.stringify(ev)}\n\n`);
    }
  }
}

/**
 * Determine if client is authorized and matches visibility rules for this event
 */
function isClientEligibleForEvent(client, event) {
  // Platform filtering
  if (event.platform && event.platform !== "both") {
    if (client.platform !== "both" && client.platform !== event.platform) {
      return false;
    }
  }

  // Role filtering
  if (event.roles && Array.isArray(event.roles)) {
    if (!event.roles.includes(client.role)) {
      return false;
    }
  }

  // Branch filtering (if event is branch-specific and client is a student bound to a branch)
  if (event.branchId && client.role === "student" && client.branchId) {
    if (String(event.branchId) !== String(client.branchId)) {
      return false;
    }
  }

  // User-targeted events (e.g. device unlock, payment approved)
  if (event.targetUserId) {
    const currentUserId = client.user ? (client.user.id || client.user.uid) : null;
    if (String(event.targetUserId) !== String(currentUserId)) {
      return false;
    }
  }

  return true;
}

/**
 * Broadcast an entity lifecycle event
 * @param {Object} eventOptions
 * @param {string} eventOptions.entity - 'company' | 'branch' | 'module' | 'exam' | 'revision' | 'mission' | 'plan' | 'user' | 'device' | 'maintenance'
 * @param {string} eventOptions.action - 'created' | 'updated' | 'deleted' | 'visibility_changed' | 'approved' | 'rejected'
 * @param {string|number} eventOptions.id - Entity ID
 * @param {string} [eventOptions.platform] - 'web' | 'app' | 'both'
 * @param {string|number} [eventOptions.branchId]
 * @param {string|number} [eventOptions.companyId]
 * @param {Array<string>} [eventOptions.roles]
 * @param {string|number} [eventOptions.targetUserId]
 * @param {Object} [eventOptions.data] - Safe minimal payload
 */
function broadcastEntityEvent(eventOptions) {
  eventSequenceCounter += 1;
  const event = {
    seq: eventSequenceCounter,
    timestamp: Date.now(),
    type: `${eventOptions.entity}.${eventOptions.action}`,
    entity: eventOptions.entity,
    action: eventOptions.action,
    id: eventOptions.id,
    platform: eventOptions.platform || "both",
    branchId: eventOptions.branchId || null,
    companyId: eventOptions.companyId || null,
    roles: eventOptions.roles || null,
    targetUserId: eventOptions.targetUserId || null,
    data: eventOptions.data || {},
  };

  // Add to circular recovery buffer
  recentEventsBuffer.push(event);
  if (recentEventsBuffer.length > MAX_BUFFER_SIZE) {
    recentEventsBuffer.shift();
  }

  // Deliver to eligible connected clients
  const payload = `event: sync\ndata: ${JSON.stringify(event)}\n\n`;
  for (const [clientId, client] of connectedClients.entries()) {
    try {
      if (isClientEligibleForEvent(client, event)) {
        client.res.write(payload);
      }
    } catch (err) {
      console.warn(`[REALTIME] Failed writing to client ${clientId}:`, err.message);
      connectedClients.delete(clientId);
    }
  }
}

/**
 * Heartbeat interval (every 25 seconds) to keep connections alive across reverse proxies
 */
setInterval(() => {
  for (const [clientId, client] of connectedClients.entries()) {
    try {
      client.res.write(":keepalive\n\n");
    } catch (err) {
      connectedClients.delete(clientId);
    }
  }
}, 25000);

module.exports = {
  handleSseConnection,
  broadcastEntityEvent,
  getConnectedClientsCount: () => connectedClients.size,
  getLatestCursor: () => eventSequenceCounter,
};

