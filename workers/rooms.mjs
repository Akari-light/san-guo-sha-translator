const lifetime = 24 * 60 * 60 * 1000;
const roomRoute = /^\/api\/rooms\/([0-9a-f]{32})\/(create|join|state|selection|leave|watch)$/;
const tokenPattern = /^[0-9a-f]{64}$/;
const selectionId = /^[A-Za-z0-9_.:-]{1,100}$/;
const limit = 10;

const error = (message, status) => Response.json({ error: message }, {
  status, headers: { 'Cache-Control': 'no-store' },
});
const response = (value) => Response.json(value, {
  headers: { 'Cache-Control': 'no-store' },
});

export default {
  fetch(request, env) {
    const url = new URL(request.url);
    if (!url.pathname.startsWith('/api/')) return env.ASSETS.fetch(request);
    const route = roomRoute.exec(url.pathname);
    if (!route) return error('Unknown room request.', 404);
    const origin = request.headers.get('Origin');
    if (origin && origin !== url.origin) return error('Request origin is not allowed.', 403);
    return env.ROOMS.get(env.ROOMS.idFromName(route[1])).fetch(request);
  },
};

async function tokenDigest(token) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(token));
  return Array.from(new Uint8Array(hash), (byte) => byte.toString(16).padStart(2, '0')).join('');
}

function roomSnapshot(room, sockets) {
  const active = new Set(sockets.map((socket) => socket.deserializeAttachment()?.playerId));
  const { id, coordinatorPlayerId, revision, expiry, players } = room;
  return {
    roomId: id, roomCode: id.slice(0, 6).toUpperCase(), coordinatorPlayerId,
    revision, expiresAt: expiry, status: 'active',
    players: players.map(({ tokenHash, ...player }) => ({
      ...player, presence: active.has(player.playerId) ? 'online' : 'away',
    })),
  };
}

function close(socket, code = 1000, reason = 'Room closed') {
  try { socket.close(code, reason); } catch { /* The client may have disconnected. */ }
}

export class OnlineRoom {
  constructor(ctx) {
    this.ctx = ctx;
    this.storage = ctx.storage;
  }

  async fetch(request) {
    const route = roomRoute.exec(new URL(request.url).pathname);
    if (!route) return error('Unknown room request.', 404);
    const [, id, action] = route;
    if (action === 'watch') return this.watch(request);
    if (request.method !== (action === 'state' ? 'GET' : 'POST')) return error('Method not allowed.', 405);
    const token = request.headers.get('Authorization')?.replace(/^Bearer /, '');
    if (!token || !tokenPattern.test(token)) return error('A room credential is required.', 401);
    let body = {};
    if (['create', 'join', 'selection'].includes(action)) {
      try {
        const raw = await request.text();
        if (raw.length > 2048) return error('Room request is too large.', 413);
        body = JSON.parse(raw);
        if (!body || typeof body !== 'object' || Array.isArray(body)) return error('Invalid room data.', 400);
      } catch {
        return error('Invalid room data.', 400);
      }
      if ([body.generalId, body.skinId].some((value) => value != null &&
          (typeof value !== 'string' || !selectionId.test(value)))) return error('Invalid selection.', 400);
    }
    const tokenHash = await tokenDigest(token);
    return this.ctx.blockConcurrencyWhile(() => this.apply(id, action, tokenHash, body));
  }

  async apply(id, action, tokenHash, body) {
    const now = Date.now();
    let room = await this.storage.get('room');
    if (room && room.expiry <= now) {
      await this.removeRoom();
      room = undefined;
    }
    if (!room && action !== 'create') return error('This room has expired or does not exist.', 404);
    const create = !room;
    room ??= { id, players: [], revision: 0, coordinatorPlayerId: null };
    const player = room.players.find((candidate) => candidate.tokenHash === tokenHash);
    if (action === 'create' && !create && !player) return error('This room already exists.', 409);

    if (action === 'create' || action === 'join') {
      if (player) return this.reply(room, player.playerId);
      if (room.players.length >= limit) return error('This room already has ten players.', 409);
      const displayName = typeof body.displayName === 'string' ? body.displayName.trim() : '';
      if (!displayName || displayName.length > 40) return error('Enter a display name of 1 to 40 characters.', 400);
      const playerId = crypto.randomUUID();
      room.players.push({
        playerId, tokenHash, displayName, joinedAt: now, lastSeenAt: now,
        generalId: body.generalId ?? null, skinId: body.generalId ? body.skinId ?? null : null,
      });
      room.coordinatorPlayerId ??= playerId;
      await this.save(room, now, create);
      return this.reply(room, playerId);
    }

    if (!player) return error('Your seat is no longer in this room.', 403);
    if (action === 'state') return this.reply(room, player.playerId);
    if (action === 'selection') {
      player.generalId = body.generalId ?? null;
      player.skinId = player.generalId ? body.skinId ?? null : null;
      player.lastSeenAt = now;
      await this.save(room, now);
      return this.reply(room, player.playerId);
    }
    if (action === 'leave') {
      room.players = room.players.filter((candidate) => candidate.playerId !== player.playerId);
      if (!room.players.length) {
        await this.removeRoom();
      } else {
        if (room.coordinatorPlayerId === player.playerId) room.coordinatorPlayerId = room.players[0].playerId;
        for (const socket of this.ctx.getWebSockets()) {
          if (socket.deserializeAttachment()?.playerId === player.playerId) close(socket, 4003, 'Seat removed');
        }
        await this.save(room, now);
      }
      return response({ room: null });
    }
    return error('Unknown room request.', 404);
  }

  reply(room, playerId) {
    return response({ room: roomSnapshot(room, this.ctx.getWebSockets()), playerId });
  }

  async save(room, now, create = false) {
    room.revision++;
    room.expiry = now + lifetime;
    if (create) await this.storage.setAlarm(room.expiry);
    await this.storage.put('room', room);
    this.broadcast(room);
  }

  async watch(request) {
    if (request.method !== 'GET' || request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return error('A WebSocket upgrade is required.', 426);
    }
    const room = await this.storage.get('room');
    if (!room || room.expiry <= Date.now()) return error('This room has expired.', 404);
    if (this.ctx.getWebSockets().length >= 30) return error('Too many room connections.', 429);
    const pair = new WebSocketPair();
    this.ctx.acceptWebSocket(pair[1]);
    pair[1].serializeAttachment(null);
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  async webSocketMessage(socket, message) {
    if (socket.deserializeAttachment()?.playerId || typeof message !== 'string' || !tokenPattern.test(message)) {
      close(socket, 4001, 'Invalid room credential');
      return;
    }
    const tokenHash = await tokenDigest(message);
    await this.ctx.blockConcurrencyWhile(async () => {
      const room = await this.storage.get('room');
      const player = room?.players.find((candidate) => candidate.tokenHash === tokenHash);
      if (!player || room.expiry <= Date.now()) {
        close(socket, 4003, 'Seat removed or room expired');
        return;
      }
      socket.serializeAttachment({ playerId: player.playerId });
      this.broadcast(room);
    });
  }

  async webSocketClose(socket, code) {
    close(socket, code === 1006 ? 1000 : code);
    const room = await this.storage.get('room');
    if (room) this.broadcast(room, socket);
  }

  async webSocketError(socket) {
    await this.webSocketClose(socket, 1011);
  }

  broadcast(room, exclude) {
    const sockets = this.ctx.getWebSockets().filter((socket) => socket !== exclude && socket.readyState === 1);
    const snapshot = JSON.stringify({ room: roomSnapshot(room, sockets) });
    for (const socket of sockets) {
      if (!socket.deserializeAttachment()?.playerId) continue;
      try { socket.send(snapshot); } catch { close(socket, 1011, 'Connection lost'); }
    }
  }

  async alarm() {
    const room = await this.storage.get('room');
    if (room?.expiry > Date.now()) {
      await this.storage.setAlarm(room.expiry);
      return;
    }
    if (room) await this.removeRoom();
  }

  async removeRoom() {
    await this.storage.delete('room');
    for (const socket of this.ctx.getWebSockets()) close(socket, 4003, 'Room closed');
  }
}
