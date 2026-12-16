
const WS_URL =
  import.meta.env.VITE_WS_URL || "ws://localhost:3000/ws";

export function connectWebSocket(
  onMessage: (data: Record<string, unknown>) => void,
  onStatusChange?: (connected: boolean) => void,
): WebSocket {
  const socket = new WebSocket(WS_URL);

  socket.onopen = () => {
    onStatusChange?.(true);
  };

  socket.onmessage = (message) => {
    try {
      const data = JSON.parse(message.data);

      if (data && typeof data === "object") {
        onMessage(data as Record<string, unknown>);
      }
    } catch {
      console.error("Unable to parse WebSocket message");
    }
  };

  socket.onclose = () => {
    onStatusChange?.(false);
  };

  socket.onerror = () => {
    onStatusChange?.(false);
  };

  return socket;
}

