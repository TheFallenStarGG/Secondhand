import { DurableObject } from "cloudflare:workers";

const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const ICE = [{ urls: ["stun:stun.cloudflare.com:3478"] }];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.headers.get("Upgrade") !== "websocket") return new Response("Secondhand signalling");
    if (url.pathname === "/lobby") return env.HUB.get(env.HUB.idFromName("global")).fetch(request);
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
        const ready = JSON.stringify({ type: "ready", ice: ICE });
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
    if (this.ctx.getWebSockets("join").length) return;
    for (const socket of this.ctx.getWebSockets()) socket.close(4002, "Room expired");
  }
}

const LOBBY_LIMIT = 40;
const num = (value, limit) => Math.max(-limit, Math.min(limit, Number(value) || 0));

// One shared lobby. Each player's state lives on their socket, so it survives hibernation.
export class Hub extends DurableObject {
  fetch() {
    const [client, server] = Object.values(new WebSocketPair());
    if (this.ctx.getWebSockets().length >= LOBBY_LIMIT) {
      server.accept();
      server.send(JSON.stringify({ t: "full" }));
      server.close(4000, "Lobby full");
    } else {
      this.ctx.acceptWebSocket(server);
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  players(except) {
    return this.ctx.getWebSockets()
      .filter((socket) => socket !== except)
      .map((socket) => [socket, socket.deserializeAttachment()])
      .filter(([, player]) => player);
  }

  send(socket, message) {
    try { socket.send(JSON.stringify(message)); } catch {}
  }

  broadcast(from, message) {
    for (const [socket] of this.players(from)) this.send(socket, message);
  }

  webSocketMessage(socket, text) {
    if (typeof text !== "string" || text.length > 500) return socket.close(4001, "Bad message");
    let message;
    try { message = JSON.parse(text); } catch { return; }
    if (!message) return;
    let me = socket.deserializeAttachment();

    if (message.t === "hello" && !me) {
      const others = this.players(socket);
      const id = 1 + others.reduce((top, [, player]) => Math.max(top, player.id), 0);
      const name = String(message.n || "").replace(/[\u0000-\u001f]/g, "").trim().slice(0, 16) || "Player";
      me = { id, n: name, x: 0, y: 0, z: 9, r: 0, p: -1, m: 0 };
      socket.serializeAttachment(me);
      this.send(socket, { t: "welcome", id, players: others.map(([, player]) => player) });
      this.broadcast(socket, { t: "join", player: me });
      return;
    }
    if (!me) return;

    if (message.t === "s") {
      const pad = Number.isInteger(message.p) && message.p >= 0 && message.p < 8 ? message.p : -1;
      const moved = pad !== me.p;
      Object.assign(me, { x: num(message.x, 20), y: num(message.y, 20), z: num(message.z, 20), r: num(message.r, 1000), p: pad });
      if (pad < 0) me.m = 0;
      this.broadcast(socket, { t: "s", id: me.id, x: me.x, y: me.y, z: me.z, r: me.r, p: me.p });
      if (moved && pad >= 0 && !me.m) {
        // Pads pair up as 0+1, 2+3 and so on. Whoever got there first hosts.
        const partner = this.players(socket).find(([, player]) => player.p === (pad ^ 1) && !player.m);
        if (partner) {
          const [other, them] = partner;
          me.m = them.id;
          them.m = me.id;
          other.serializeAttachment(them);
          this.send(other, { t: "match", role: "host", name: me.n });
          this.send(socket, { t: "match", role: "join", name: them.n });
        }
      }
      socket.serializeAttachment(me);
    } else if (message.t === "code" && me.m && /^[A-Z2-9]{5}$/.test(message.c)) {
      const partner = this.players(socket).find(([, player]) => player.id === me.m);
      if (partner) this.send(partner[0], { t: "code", c: message.c });
    }
  }

  webSocketClose(socket) {
    const me = socket.deserializeAttachment();
    if (me) this.broadcast(socket, { t: "gone", id: me.id });
    socket.serializeAttachment(null);
    try { socket.close(1000); } catch {}
  }

  webSocketError(socket) {
    this.webSocketClose(socket);
  }
}
