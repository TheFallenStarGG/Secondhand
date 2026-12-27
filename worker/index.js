import { DurableObject } from "cloudflare:workers";

const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const STUN = [{ urls: ["stun:stun.cloudflare.com:3478"] }];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.headers.get("Upgrade") !== "websocket") return new Response("Secondhand signalling");
    let code;
    if (url.pathname === "/host") {
      code = [...crypto.getRandomValues(new Uint8Array(5))].map((n) => LETTERS[n % LETTERS.length]).join("");
    } else if (url.pathname === "/join") {
      code = (url.searchParams.get("code") || "").toUpperCase();
    }
    if (!/^[A-Z2-9]{5}$/.test(code || "")) return new Response("Bad request", { status: 400 });
    url.searchParams.set("code", code);
    return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(new Request(url, request));
  },
};

async function iceServers(env) {
  try {
    const reply = await fetch(`https://rtc.live.cloudflare.com/v1/turn/keys/${env.TURN_KEY_ID}/credentials/generate-ice-servers`, {
      method: "POST",
      headers: { Authorization: `Bearer ${env.TURN_API_TOKEN}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ttl: 21600 }),
    });
    if (!reply.ok) return STUN;
    const data = await reply.json();
    return [data.iceServers]
      .flat()
      .map((s) => ({ ...s, urls: [s.urls].flat().filter((u) => !/:53(\?|$)|transport=tcp|^turns:/.test(u)) }))
      .filter((s) => s.urls.length);
  } catch {
    return STUN;
  }
}

export class Room extends DurableObject {
  async fetch(request) {
    const url = new URL(request.url);
    const role = url.pathname === "/host" ? "host" : "join";
    const [client, server] = Object.values(new WebSocketPair());
    const hosts = this.ctx.getWebSockets("host");
    let error = "";
    if (role === "host" && hosts.length) error = "Code taken, try again";
    if (role === "join" && !hosts.length) error = "No room with that code";
    if (role === "join" && this.ctx.getWebSockets("join").length) error = "Room is full";
    if (error) {
      server.accept();
      server.send(JSON.stringify({ type: "error", text: error }));
      server.close(4000, error);
    } else {
      this.ctx.acceptWebSocket(server, [role]);
      if (role === "host") {
        server.send(JSON.stringify({ type: "code", code: url.searchParams.get("code") }));
        await this.ctx.storage.setAlarm(Date.now() + 600000);
      } else {
        const ready = JSON.stringify({ type: "ready", ice: await iceServers(this.env) });
        for (const socket of [hosts[0], server]) socket.send(ready);
      }
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  others(socket) {
    const mine = this.ctx.getTags(socket)[0];
    return this.ctx.getWebSockets(mine === "host" ? "join" : "host");
  }

  webSocketMessage(socket, message) {
    if (typeof message !== "string" || message.length > 16000) return socket.close(4001, "Bad message");
    for (const other of this.others(socket)) other.send(message);
  }

  webSocketClose(socket) {
    for (const other of this.others(socket)) {
      try { other.send(JSON.stringify({ type: "left" })); } catch {}
    }
    try { socket.close(1000); } catch {}
  }

  alarm() {
    for (const socket of this.ctx.getWebSockets()) socket.close(4002, "Room expired");
  }
}
