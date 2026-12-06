"use strict";

const http = require("node:http");
const { WebSocketServer, WebSocket } = require("ws");

const PORT = Number(process.env.PORT || 10000);
const MAX_PLAYERS = 6;
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const rooms = new Map();
const peers = new Map();

function send(ws, message) {
  if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(message));
}

function fail(ws, message) {
  send(ws, { type: "error", message });
}

function createCode() {
  for (let attempt = 0; attempt < 100; attempt += 1) {
    let code = "";
    for (let i = 0; i < 8; i += 1) code += CODE_CHARS[Math.floor(Math.random() * CODE_CHARS.length)];
    if (!rooms.has(code)) return code;
  }
  throw new Error("room code allocation exhausted");
}

function leave(ws) {
  const state = peers.get(ws);
  if (!state) return;
  peers.delete(ws);
  const room = rooms.get(state.code);
  if (!room) return;

  room.members.delete(state.peerId);
  if (state.peerId === room.hostId) {
    for (const member of room.members.values()) send(member.ws, { type: "host_disconnected" });
    for (const member of room.members.values()) peers.delete(member.ws);
    rooms.delete(state.code);
    return;
  }

  const host = room.members.get(room.hostId);
  if (host) send(host.ws, { type: "signaling_disconnected", peer_id: state.peerId });
}

const server = http.createServer((request, response) => {
  if (request.url === "/health") {
    response.writeHead(200, { "content-type": "application/json" });
    response.end(JSON.stringify({ ok: true, rooms: rooms.size }));
    return;
  }
  response.writeHead(200, { "content-type": "text/plain; charset=utf-8" });
  response.end("Miuchi WebRTC signaling service\n");
});

const wss = new WebSocketServer({ server, path: "/", maxPayload: 64 * 1024 });
wss.on("connection", (ws) => {
  ws.on("message", (raw) => {
    let message;
    try { message = JSON.parse(raw.toString()); } catch { fail(ws, "Invalid message."); return; }
    const state = peers.get(ws);

    if (message.type === "ping") { send(ws, { type: "pong" }); return; }

    if (message.type === "create_room") {
      if (state) { fail(ws, "This connection already joined a room."); return; }
      const code = createCode();
      const member = { ws, peerId: 1 };
      const room = { code, hostId: 1, members: new Map([[1, member]]) };
      rooms.set(code, room);
      peers.set(ws, { code, peerId: 1 });
      send(ws, { type: "room_created", room_code: code, peer_id: 1 });
      return;
    }

    if (message.type === "join_room") {
      if (state) { fail(ws, "This connection already joined a room."); return; }
      const code = String(message.room_code || "").trim().toUpperCase();
      const room = rooms.get(code);
      if (!room) { fail(ws, "招待コードが見つかりません。ホストに新しいコードを確認してください。"); return; }
      if (room.members.size >= MAX_PLAYERS) { fail(ws, "この部屋は満員です。"); return; }
      let peerId = 2;
      while (room.members.has(peerId)) peerId += 1;
      const member = { ws, peerId };
      room.members.set(peerId, member);
      peers.set(ws, { code, peerId });
      send(ws, { type: "room_joined", room_code: code, peer_id: peerId });
      send(room.members.get(room.hostId).ws, { type: "peer_joined", peer_id: peerId });
      return;
    }

    if (message.type === "signal") {
      if (!state) { fail(ws, "Join a room before signaling."); return; }
      const room = rooms.get(state.code);
      const target = Number(message.peer_id);
      if (!room || !room.members.has(target) || target === state.peerId || !message.signal || typeof message.signal !== "object") {
        fail(ws, "Invalid signaling target.");
        return;
      }
      send(room.members.get(target).ws, { type: "signal", from_peer: state.peerId, signal: message.signal });
      return;
    }

    fail(ws, "Unknown message type.");
  });

  ws.on("close", () => leave(ws));
  ws.on("error", () => leave(ws));
});

server.listen(PORT, "0.0.0.0", () => console.log(`Miuchi signaling listening on ${PORT}`));
