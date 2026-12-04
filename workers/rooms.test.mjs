import assert from 'node:assert/strict';
import test from 'node:test';
import worker, { OnlineRoom } from './rooms.mjs';

const id = 'a'.repeat(32);
const endpoint = 'https://qa.example/api/rooms/' + id + '/';
const credential = (index) => index.toString(16).padStart(64, 'a');

function harness() {
  const db = new Map();
  let alarmAt;
  const sockets = [];
  let pending = Promise.resolve();
  const ctx = {
    storage: {
      get: async (key) => structuredClone(db.get(key)),
      put: async (key, value) => db.set(key, structuredClone(value)),
      delete: async (key) => db.delete(key),
      setAlarm: async (time) => { alarmAt = time; },
    },
    blockConcurrencyWhile(callback) {
      const result = pending.then(callback);
      pending = result.catch(() => {});
      return result;
    },
    getWebSockets: () => sockets,
  };
  const obj = new OnlineRoom(ctx);
  const request = (action, index, body = {}) => obj.fetch(new Request(endpoint + action, {
    method: action === 'state' ? 'GET' : 'POST',
    headers: { Authorization: 'Bearer ' + credential(index) },
    body: action === 'state' ? undefined : JSON.stringify(body),
  }));
  return { request, obj, db, sockets, alarm: () => alarmAt };
}

test('join and create are retryable, snapshots omit credentials, and refresh restores the same seat', async () => {
  const { request, alarm } = harness();
  const host = await (await request('create', 1, { displayName: 'Mei' })).json();
  assert.ok(alarm() > Date.now());
  assert.equal(host.room.coordinatorPlayerId, host.playerId);
  assert.equal((await request('create', 2, { displayName: 'Other' })).status, 409);
  const joined = await (await request('join', 2, { displayName: 'Arvin' })).json();
  const retried = await (await request('join', 2, { displayName: 'Arvin' })).json();
  const refreshed = await (await request('state', 2)).json();
  assert.equal(joined.playerId, retried.playerId);
  assert.equal(joined.playerId, refreshed.playerId);
  assert.equal(refreshed.room.players.length, 2);
  assert.ok(refreshed.room.players.every(player => !('tokenHash' in player)));
});

test('concurrent selections are applied independently and the coordinator hands off', async () => {
  const { request } = harness();
  const host = await (await request('create', 1, { displayName: 'Mei' })).json();
  const guest = await (await request('join', 2, { displayName: 'Arvin' })).json();
  await Promise.all([
    request('selection', 1, { generalId: 'SHU001' }),
    request('selection', 2, { generalId: 'LE011', skinId: 'LE011-2', playerId: host.playerId }),
  ]);
  assert.equal((await request('selection', 3, { generalId: 'SHU001' })).status, 403);
  const { room } = await (await request('state', 2)).json();
  assert.deepEqual(room.players.map(player => player.generalId), ['SHU001', 'LE011']);
  assert.equal(room.revision, 4);
  await request('leave', 1);
  assert.equal((await (await request('state', 2)).json()).room.coordinatorPlayerId, guest.playerId);
  await request('leave', 2);
  assert.equal((await request('state', 2)).status, 404);
});

test('room capacity and expiry are enforced', async () => {
  const { obj, db, request } = harness();
  await request('create', 1, { displayName: 'Player 1' });
  const results = await Promise.all(Array.from({ length: 10 }, (_, i) =>
    request('join', i + 2, { displayName: 'Player ' + (i + 2) })));
  assert.equal(results.filter(result => result.ok).length, 9);
  assert.equal(results.filter(result => result.status === 409).length, 1);
  db.get('room').expiry = Date.now() - 1;
  await obj.alarm();
  assert.equal((await request('join', 3, { displayName: 'Expired' })).status, 404);
});

test('room endpoints reject cross-origin requests and unknown paths', async () => {
  assert.equal((await worker.fetch(new Request(endpoint + 'join', {
    headers: { Origin: 'https://other.example' },
  }), {})).status, 403);
  assert.equal((await worker.fetch(new Request('https://qa.example/api/not-a-room'), {})).status, 404);
});

test('live connections receive only authenticated room snapshots', async () => {
  const { obj, request, sockets } = harness();
  const host = await (await request('create', 1, { displayName: 'Mei' })).json();
  function client() {
    let attachment;
    const queued = [];
    return {
      readyState: 1, queued,
      deserializeAttachment: () => attachment,
      serializeAttachment: (value) => { attachment = value; },
      send: (message) => queued.push(JSON.parse(message)),
      close: () => {},
    };
  }
  const hostSocket = client();
  const unknown = client();
  sockets.push(hostSocket, unknown);
  await obj.webSocketMessage(hostSocket, credential(1));
  assert.equal(hostSocket.queued.at(-1).room.players[0].presence, 'online');
  await request('selection', 1, { generalId: 'SHU001' });
  assert.equal(hostSocket.queued.at(-1).room.players[0].generalId, 'SHU001');
  assert.equal(hostSocket.queued.at(-1).room.players[0].playerId, host.playerId);
  assert.equal(unknown.queued.length, 0);
});
