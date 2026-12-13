// Real-Time Event Listener & Cache Invalidator for HireGrid React Website
import { invalidateCache } from "./api";

let eventSource = null;
let lastCursor = 0;
let reconnectTimer = null;
const listeners = new Set();

const API_URL =
  import.meta.env.VITE_API_URL || (import.meta.env.DEV ? "http://localhost:5000" : "https://hiregrid-webversion.onrender.com");

const BASE_URL = API_URL.endsWith("/api") ? API_URL : `${API_URL}/api`;

/**
 * Connect to SSE real-time sync stream
 */
export function connectRealtime(token) {
  if (eventSource) {
    eventSource.close();
  }

  const streamUrl = `${BASE_URL}/realtime/stream?platform=web${token ? `&token=${encodeURIComponent(token)}` : ""}${lastCursor ? `&cursor=${lastCursor}` : ""}`;

  try {
    eventSource = new EventSource(streamUrl);

    eventSource.addEventListener("handshake", (e) => {
      try {
        const payload = JSON.parse(e.data);
        if (payload.currentCursor) {
          lastCursor = payload.currentCursor;
        }
      } catch (err) {
        console.warn("[REALTIME] Handshake parse error:", err);
      }
    });

    eventSource.addEventListener("sync", (e) => {
      try {
        const event = JSON.parse(e.data);
        if (event.seq) {
          lastCursor = Math.max(lastCursor, event.seq);
        }

        // Automatic React API cache eviction based on affected entity
        if (event.entity === "company") {
          invalidateCache("/companies");
        } else if (event.entity === "branch") {
          invalidateCache("/branches");
          invalidateCache("/companies");
        } else if (event.entity === "module") {
          invalidateCache("/modules");
        } else if (event.entity === "exam") {
          invalidateCache("/exams");
        } else if (event.entity === "hierarchy") {
          invalidateCache("/hierarchy");
        } else if (event.entity === "revision") {
          invalidateCache("/admin/revision-modules");
          invalidateCache("/revisions");
        } else if (event.entity === "mission") {
          invalidateCache("/placement-missions");
        } else if (event.entity === "plan") {
          invalidateCache("/plans");
        }

        // Notify registered subscribers / React components
        for (const cb of listeners) {
          try {
            cb(event);
          } catch (listenerErr) {
            console.error("[REALTIME] Listener error:", listenerErr);
          }
        }

        // Dispatch window event for decoupled listeners
        window.dispatchEvent(new CustomEvent("hiregrid:sync", { detail: event }));
      } catch (err) {
        console.error("[REALTIME] Error handling sync event:", err);
      }
    });

    eventSource.onerror = () => {
      if (eventSource) {
        eventSource.close();
        eventSource = null;
      }
      clearTimeout(reconnectTimer);
      reconnectTimer = setTimeout(() => {
        connectRealtime(token);
      }, 5000);
    };
  } catch (err) {
    console.warn("[REALTIME] Failed to establish SSE connection:", err);
  }
}

/**
 * Disconnect real-time stream
 */
export function disconnectRealtime() {
  clearTimeout(reconnectTimer);
  if (eventSource) {
    eventSource.close();
    eventSource = null;
  }
}

/**
 * Subscribe to sync events
 * @param {Function} callback - (event) => void
 * @returns {Function} unsubscribe function
 */
export function subscribeRealtime(callback) {
  listeners.add(callback);
  return () => {
    listeners.delete(callback);
  };
}

