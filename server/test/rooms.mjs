// Tests the room server while it runs: npm run dev, then npm test.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

const BASE = process.env.ROOMS ?? "http://127.0.0.1:8787";
const RULES = { board_size: 5, kadi_required: true, three_bonus_forfeit: true, exact_finish: true, entry_needs_bonus: false, pairs: false };

async function create(seats, rules = RULES) {
  const reply = await fetch(`${BASE}/rooms`, { method: "POST", body: JSON.stringify({ seats, rules }) });
  return { status: reply.status, ...(await reply.json()) };
}

const secret = () => randomBytes(20).toString("hex");

class Device {
  constructor(code) {
    this.inbox = [];
    this.waiting = [];
    this.closed = null;
    this.socket = new WebSocket(`${BASE.replace("http", "ws")}/rooms/${code}/ws`);
    this.opened = new Promise((ok) => {
      this.socket.onopen = () => ok(true);
      this.socket.onerror = () => ok(false);
    });
    this.socket.onmessage = (event) => {
      if (event.data === "pong") return;
      this.inbox.push(JSON.parse(event.data));
      this.waiting.splice(0).forEach((wake) => wake());
    };
    this.socket.onclose = (event) => {
      this.closed = event.code;
      this.waiting.splice(0).forEach((wake) => wake());
    };
  }
  send(message) {
    this.socket.send(typeof message === "string" ? message : JSON.stringify(message));
  }
  async next(type, test = () => true, ms = 9000) {
    const until = Date.now() + ms;
    for (;;) {
      const at = this.inbox.findIndex((m) => m.t === type && test(m));
      if (at >= 0) return this.inbox.splice(at, 1)[0];
      const left = until - Date.now();
      if (left <= 0) throw new Error(`no "${type}" message; got ${JSON.stringify(this.inbox).slice(0, 300)}, closed ${this.closed}`);
      await new Promise((wake) => { this.waiting.push(wake); setTimeout(wake, left); });
    }
  }
  async quiet(type, ms = 250) {
    await new Promise((r) => setTimeout(r, ms));
    return !this.inbox.some((m) => m.t === type);
  }
  async join(token) {
    assert.ok(await this.opened, "socket opens");
    this.token = token ?? secret();
    this.send({ t: "join", token: this.token, returning: token !== undefined });
    return { ...(await this.next("welcome")), token: this.token };
  }
  close() {
    this.socket.close();
  }
}

async function table(seats, rules) {
  const room = await create(seats, rules);
  assert.equal(room.status, 200, JSON.stringify(room));
  const devices = [new Device(room.code)];
  const seated = [await devices[0].join(room.token)];
  for (let i = 1; i < seats.filter((k) => k === 0).length; i++) {
    devices.push(new Device(room.code));
    seated.push(await devices[i].join());
  }
  return { room, devices, seated };
}

const tests = {
  async "a room has a six-letter code with no confusing letters"() {
    const room = await create([0, 4, 0, 4]);
    assert.match(room.code, /^[BCDFGHJKMNPQRTVWXYZ2346789]{6}$/);
    assert.equal(room.seat, 0);
    assert.match(room.token, /^[0-9a-f]{40}$/);
  },
  async "friends join by code and the game starts when all are in"() {
    const { devices, seated } = await table([0, 1, 0, 0]);
    assert.deepEqual(seated.map((s) => s.seat), [0, 2, 3]);
    for (const d of devices) await d.next("start");
    const late = new Device(seated[0].code);
    await late.opened;
    late.send({ t: "join", token: secret() });
    assert.equal((await late.next("error")).error, "started");
    devices.forEach((d) => d.close());
  },
  async "secrets are never shown to other players"() {
    const { devices, seated, room } = await table([0, 4, 0, 4]);
    const first = JSON.stringify([...devices[0].inbox, { ...seated[0], token: "" }]);
    assert.ok(!first.includes(seated[1].token));
    assert.ok(!JSON.stringify(seated[1]).includes(room.token));
    assert.ok(!JSON.stringify(seated[1].seats).includes("key"));
    devices.forEach((d) => d.close());
  },
  async "the room throws the shells, whatever the device claims"() {
    const { devices } = await table([0, 4, 0, 4]);
    await devices[1].next("start");
    const seen = new Map();
    for (let n = 0; n < 60; n++) {
      devices[0].send({ t: "throw", n, seat: 0, value: 8 });
      const { entry } = await devices[1].next("act");
      assert.equal(entry.n, n);
      assert.ok([1, 2, 3, 4, 8].includes(entry.value));
      seen.set(entry.value, (seen.get(entry.value) ?? 0) + 1);
    }
    assert.ok(seen.size >= 3, "throws vary");
    assert.ok((seen.get(8) ?? 0) < 30, "claimed bara is ignored");
    devices.forEach((d) => d.close());
  },
  async "nobody can act for another person, or twice for one turn"() {
    const { devices } = await table([0, 4, 0, 4]);
    await devices[0].next("start");
    devices[1].send({ t: "throw", n: 0, seat: 0 });
    assert.ok(await devices[0].quiet("act"), "seat 2 cannot throw for seat 0");
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    devices[0].send({ t: "throw", n: 5, seat: 0 });
    await devices[1].next("act");
    assert.ok(await devices[1].quiet("act"), "one throw, not three");
    devices.forEach((d) => d.close());
  },
  async "a dropped player rejoins the same seat with the whole game so far"() {
    const { devices, seated } = await table([0, 4, 0, 4]);
    await devices[0].next("start");
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    const { entry } = await devices[1].next("act");
    devices[1].close();
    await devices[0].next("seats", (m) => !m.seats[2].here);
    devices[0].send({ t: "move", n: 1, seat: 0, piece: 1, value: 3, pair: false });
    await devices[0].next("act", (m) => m.entry.n === 1);
    const back = new Device(seated[0].code);
    const again = await back.join(seated[1].token);
    assert.equal(again.seat, 2);
    assert.ok(again.started);
    assert.deepEqual(again.log, [entry, { n: 1, t: "move", seat: 0, piece: 1, value: 3, pair: false }]);
    await devices[0].next("seats", (m) => m.seats[2].here);
    [devices[0], back].forEach((d) => d.close());
  },
  async "a computer can stand in for someone away, until they return"() {
    const { devices, seated } = await table([0, 4, 0, 4]);
    await devices[0].next("start");
    devices[0].send({ t: "stand_in", seat: 2 });
    assert.ok(!(await devices[0].next("seats")).seats[2].stand_in, "not while they are here");
    devices[1].close();
    await devices[0].next("seats", (m) => !m.seats[2].here);
    devices[0].send({ t: "stand_in", seat: 2 });
    await devices[0].next("seats", (m) => m.seats[2].stand_in);
    devices[0].send({ t: "throw", n: 0, seat: 2 });
    assert.equal((await devices[0].next("act")).entry.seat, 2);
    const back = new Device(seated[0].code);
    const again = await back.join(seated[1].token);
    assert.equal(again.seats[2].stand_in, false);
    devices[0].send({ t: "throw", n: 1, seat: 2 });
    assert.ok(await devices[0].quiet("act"), "their seat is theirs again");
    [devices[0], back].forEach((d) => d.close());
  },
  async "only one device plays the computer seats"() {
    const { devices, seated } = await table([0, 2, 0, 4]);
    assert.equal(seated[1].driver, 0);
    await devices[0].next("start");
    devices[1].send({ t: "throw", n: 0, seat: 1 });
    assert.ok(await devices[0].quiet("act"));
    devices[0].send({ t: "throw", n: 0, seat: 1 });
    await devices[1].next("act");
    devices[0].close();
    await devices[1].next("seats", (m) => m.driver === 2);
    devices[1].send({ t: "throw", n: 1, seat: 1 });
    await devices[1].next("act", (m) => m.entry.n === 1);
    devices[1].close();
  },
  async "the maker can start early, and computers fill the gaps"() {
    const { room } = { room: await create([0, 0, 0, 4]) };
    const [maker, friend] = [new Device(room.code), new Device(room.code)];
    await maker.join(room.token);
    await friend.join();
    friend.send({ t: "start" });
    assert.ok(await friend.quiet("start"), "only the maker may start");
    maker.send({ t: "start" });
    await friend.next("start");
    assert.equal((await friend.next("seats", (m) => m.seats[2].kind !== 0)).seats[2].kind, 2);
    [maker, friend].forEach((d) => d.close());
  },
  async "leaving the waiting room frees the seat, and the maker leaving closes it"() {
    const room = await create([0, 4, 0, 0]);
    const maker = new Device(room.code);
    await maker.join(room.token);
    const friend = new Device(room.code);
    const first = await friend.join();
    friend.send({ t: "leave" });
    await maker.next("seats", (m) => m.seats[2].taken);
    await maker.next("seats", (m) => !m.seats[2].taken);
    const stale = new Device(room.code);
    await stale.opened;
    stale.send({ t: "join", token: first.token, returning: true });
    assert.equal((await stale.next("error")).error, "not_yours");
    maker.send({ t: "leave" });
    await new Promise((r) => setTimeout(r, 200));
    const nobody = new Device(room.code);
    await nobody.opened;
    nobody.send({ t: "join", token: secret() });
    assert.equal((await nobody.next("error")).error, "no_room");
  },
  async "asking to join twice gives one seat, not two"() {
    const room = await create([0, 4, 0, 0]);
    const mine = secret();
    const seats = [];
    for (let i = 0; i < 2; i++) {
      const d = new Device(room.code);
      await d.opened;
      d.send({ t: "join", token: mine });
      seats.push((await d.next("welcome")).seat);
    }
    assert.deepEqual(seats, [2, 2]);
  },
  async "another game needs everyone's yes, and starts clean"() {
    const { devices } = await table([0, 4, 0, 4]);
    await devices[1].next("start");
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    await devices[1].next("act");
    devices[0].send({ t: "again" });
    await devices[1].next("seats", (m) => m.again.includes(0));
    assert.ok(await devices[1].quiet("start"), "one yes is not enough");
    devices[1].send({ t: "again" });
    await devices[1].next("start");
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    assert.equal((await devices[1].next("act")).entry.n, 0);
    devices.forEach((d) => d.close());
  },
  async "someone who has left does not stop the others playing again"() {
    const { devices, seated } = await table([0, 0, 0, 4]);
    await devices[1].next("start");
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    await devices[1].next("act");
    devices[2].close();
    await devices[0].next("seats", (m) => !m.seats[2].here);
    devices[0].send({ t: "again" });
    devices[0].send({ t: "again" });
    assert.ok(await devices[1].quiet("start"), "not before everyone present has asked");
    devices[1].send({ t: "again" });
    await devices[1].next("seats", (m) => m.again.length === 2);
    assert.ok(await devices[1].quiet("start"), "the one away gets a moment to return");
    devices[1].send({ t: "again" });
    await devices[1].next("start");
    const back = new Device(seated[0].code);
    assert.equal((await back.join(seated[2].token)).seats[2].stand_in, false);
    [devices[0], devices[1], back].forEach((d) => d.close());
  },
  async "phrases reach everyone, and only the known ones"() {
    const { devices } = await table([0, 4, 0, 4]);
    devices[0].send({ t: "say", phrase: 3 });
    assert.deepEqual(await devices[1].next("said"), { t: "said", seat: 0, phrase: 3 });
    devices[0].send({ t: "say", phrase: 99 });
    devices[0].send({ t: "say", phrase: "hello" });
    assert.ok(await devices[1].quiet("said"));
    devices.forEach((d) => d.close());
  },
  async "nonsense is refused and the room carries on"() {
    const { devices, seated } = await table([0, 4, 0, 4]);
    const code = seated[0].code;
    for (const bad of ["{", "null", "[]", '"x"', "x".repeat(900), JSON.stringify({ t: "throw", n: 0, seat: 0 })]) {
      const vandal = new Device(code);
      await vandal.opened;
      vandal.send(bad);
      assert.ok((await vandal.next("error")).error);
    }
    devices[0].send({ t: "move", n: 0, seat: 0, piece: 1e9, value: "4", pair: {} });
    devices[0].send({ t: "throw", n: 0, seat: 0 });
    assert.equal((await devices[1].next("act")).entry.t, "throw");
    devices.forEach((d) => d.close());
  },
  async "a flood gets cut off"() {
    const { devices } = await table([0, 4, 0, 4]);
    for (let i = 0; i < 120; i++) devices[1].send({ t: "say", phrase: 0 });
    assert.equal((await devices[1].next("error")).error, "busy");
    devices[0].close();
  },
  async "bad requests get plain errors"() {
    for (const body of ["{", "null", "{}", '{"seats":[4,4,4,4]}', '{"seats":[1,2,3,4]}', '{"seats":[0,4,4,4]}', '{"seats":[0,9,0,0]}']) {
      const reply = await fetch(`${BASE}/rooms`, { method: "POST", body });
      assert.ok([400, 429].includes(reply.status), `${body} gave ${reply.status}`);
    }
    assert.equal((await fetch(`${BASE}/rooms/AEIOU1/ws`)).status, 404);
    assert.equal((await fetch(`${BASE}/elsewhere`)).status, 404);
  },
};

// Making rooms is limited per caller. Locally we can pose as several.
const realFetch = globalThis.fetch;
let caller = 0;
globalThis.fetch = (url, options = {}) =>
  realFetch(url, { ...options, headers: { ...options.headers, "CF-Connecting-IP": `10.0.0.${caller++ % 200}` } });

let failed = 0;
const results = await Promise.all(Object.entries(tests).map(async ([name, run]) => {
  try {
    await run();
    return `ok    ${name}`;
  } catch (error) {
    failed++;
    return `FAIL  ${name}\n      ${String(error.message).split("\n").slice(0, 4).join("\n      ")}`;
  }
}));
console.log(results.join("\n"));
console.log(`${results.length - failed} of ${results.length} passed`);
process.exit(failed ? 1 : 0);
