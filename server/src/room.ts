import { DurableObject } from "cloudflare:workers";

export interface Env {
  ROOMS: DurableObjectNamespace<Room>;
  CREATE_LIMIT: RateLimit;
  JOIN_LIMIT: RateLimit;
}

// One room is one game. The room throws the shells and keeps the list of what
// was done, in order. It does not know the rules: every device works through
// the same list with the same rules, and skips anything not allowed. So a
// throw cannot be faked, and nobody's device is in charge.

const PERSON = 0;
const STEADY = 2;
const NOBODY = 4;
const RULES = ["entry_needs_bonus", "kadi_required", "pairs", "three_bonus_forfeit", "exact_finish"] as const;
const PHRASES = 6;
const LONGEST_GAME = 6000;
const KEEP_FOR = 21 * 24 * 60 * 60 * 1000;
const KEEP_EMPTY_FOR = 24 * 60 * 60 * 1000;

interface Seat {
  /** 0 person, 1 to 3 computer levels, 4 nobody. */
  kind: number;
  /** Fingerprint of the secret held by the device in this seat. */
  key: string | null;
  /** A computer is playing for a person who is away. */
  standIn: boolean;
}

interface Table {
  code: string;
  rules: Record<string, boolean | number>;
  seats: Seat[];
  owner: number;
  started: boolean;
  /** Seats that have asked for another game in this room. */
  again: number[];
}

type Entry =
  | { n: number; t: "throw"; seat: number; value: number }
  | { n: number; t: "move"; seat: number; piece: number; value: number; pair: boolean };

interface Attached {
  seat: number;
  /** Recent messages, for slowing down a device that floods the room. */
  since: number;
  count: number;
}

export class Room extends DurableObject<Env> {
  private table: Table | null = null;
  private length = 0;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
    ctx.blockConcurrencyWhile(async () => {
      this.table = (await ctx.storage.get<Table>("table")) ?? null;
      if (this.table) this.length = this.count();
    });
  }

  /** Called by the front door. Returns the maker's seat and secret. */
  async create(code: string, wanted: unknown): Promise<{ seat: number; token: string } | "taken" | "bad_request"> {
    if (this.table) return "taken";
    const seats = readSeats(wanted);
    if (!seats) return "bad_request";
    const owner = seats.findIndex((s) => s.kind === PERSON);
    const token = newToken();
    seats[owner].key = await fingerprint(token);
    this.ctx.storage.sql.exec("CREATE TABLE IF NOT EXISTS log (n INTEGER PRIMARY KEY, entry TEXT NOT NULL)");
    this.table = { code, rules: readRules(wanted), seats, owner, started: false, again: [] };
    this.maybeStart();
    await this.save(KEEP_EMPTY_FOR);
    return { seat: owner, token };
  }

  async fetch(): Promise<Response> {
    const pair = new WebSocketPair();
    this.ctx.acceptWebSocket(pair[1]);
    const now = Date.now();
    pair[1].serializeAttachment({ seat: -1, since: now, count: 0 } satisfies Attached);
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  async webSocketMessage(socket: WebSocket, raw: string | ArrayBuffer): Promise<void> {
    if (typeof raw !== "string" || raw.length > 500) return this.refuse(socket, "bad_request");
    const who = socket.deserializeAttachment() as Attached;
    const now = Date.now();
    if (now - who.since > 10_000) {
      who.since = now;
      who.count = 0;
    }
    who.count++;
    socket.serializeAttachment(who);
    if (who.count > 80) return this.refuse(socket, "busy");

    let message: Record<string, unknown>;
    try {
      message = JSON.parse(raw);
    } catch {
      return this.refuse(socket, "bad_request");
    }
    if (typeof message !== "object" || message === null) return this.refuse(socket, "bad_request");
    if (!this.table) return this.refuse(socket, "no_room");

    if (message.t === "join") return this.join(socket, message);
    if (who.seat < 0) return this.refuse(socket, "bad_request");
    switch (message.t) {
      case "start":
        return this.start(who.seat);
      case "throw":
      case "move":
        return this.act(socket, who.seat, message);
      case "say":
        if (isWhole(message.phrase, 0, PHRASES - 1)) this.tell({ t: "said", seat: who.seat, phrase: message.phrase });
        return;
      case "stand_in":
        return this.standIn(message);
      case "again":
        return this.playAgain(who.seat);
      case "leave":
        return this.leave(socket, who.seat);
    }
  }

  async webSocketClose(socket: WebSocket, code: number): Promise<void> {
    try {
      // Finish the goodbye. 1005 and 1006 only describe a close, so cannot be sent.
      socket.close(code === 1005 || code === 1006 ? 1000 : code);
    } catch {
      // Already closed.
    }
    this.tellSeats(socket);
  }

  async webSocketError(socket: WebSocket): Promise<void> {
    this.tellSeats(socket);
  }

  /** Rooms nobody has touched for a while are wiped completely. */
  async alarm(): Promise<void> {
    for (const socket of this.ctx.getWebSockets()) socket.close(4004, "no_room");
    this.table = null;
    this.length = 0;
    await this.ctx.storage.deleteAll();
  }

  private async join(socket: WebSocket, message: Record<string, unknown>): Promise<void> {
    const table = this.table!;
    // The device makes its own secret, so asking twice after a lost reply
    // gives the same seat, not a second one.
    if (typeof message.token !== "string" || !/^[0-9a-f]{40}$/.test(message.token)) return this.refuse(socket, "bad_request");
    const key = await fingerprint(message.token);
    if (this.table !== table) return this.refuse(socket, "no_room");
    let seat = table.seats.findIndex((s) => s.key === key);
    if (seat < 0 && message.returning === true) return this.refuse(socket, "not_yours");
    if (seat >= 0) {
      // The same seat opened twice: the newer one wins.
      for (const other of this.ctx.getWebSockets()) {
        if (other !== socket && seatOf(other) === seat) {
          other.serializeAttachment({ seat: -1, since: Date.now(), count: 0 } satisfies Attached);
          other.close(4001, "elsewhere");
        }
      }
    } else {
      if (table.started) return this.refuse(socket, "started");
      seat = table.seats.findIndex((s) => s.kind === PERSON && !s.key);
      if (seat < 0) return this.refuse(socket, "full");
      table.seats[seat].key = key;
    }
    table.seats[seat].standIn = false;
    const who = socket.deserializeAttachment() as Attached;
    socket.serializeAttachment({ ...who, seat } satisfies Attached);
    const startedNow = this.maybeStart();
    await this.save(table.started ? KEEP_FOR : KEEP_EMPTY_FOR);
    send(socket, {
      t: "welcome", code: table.code, seat, owner: table.owner,
      rules: table.rules, started: table.started && !startedNow, log: startedNow ? [] : this.entries(),
      ...this.seating(),
    });
    this.tellSeats();
    if (startedNow) this.tellStart();
  }

  private async start(seat: number): Promise<void> {
    const table = this.table!;
    if (table.started || seat !== table.owner) return;
    for (const s of table.seats) if (s.kind === PERSON && !s.key) s.kind = STEADY;
    this.maybeStart();
    await this.save(KEEP_FOR);
    this.tellSeats();
    this.tellStart();
  }

  /** Adds a throw or a move, if the sender has seen everything before it. */
  private async act(socket: WebSocket, from: number, message: Record<string, unknown>): Promise<void> {
    const table = this.table!;
    if (!table.started || !isWhole(message.seat, 0, 3)) return;
    const seat = message.seat;
    const mine = seat === from;
    const computer = table.seats[seat].standIn || (table.seats[seat].kind > PERSON && table.seats[seat].kind < NOBODY);
    if (!mine && !(computer && from === this.driver())) return;
    // Two devices can answer at once, or one can answer twice after a dropped
    // connection. Only the first is kept.
    if (message.n !== this.length || this.length >= LONGEST_GAME) return;
    let entry: Entry;
    if (message.t === "throw") {
      entry = { n: this.length, t: "throw", seat, value: throwShells((table.rules.board_size as number) - 1) };
    } else {
      if (!isWhole(message.piece, 0, 5) || !isWhole(message.value, 1, 12)) return;
      entry = { n: this.length, t: "move", seat, piece: message.piece, value: message.value, pair: message.pair === true };
    }
    this.ctx.storage.sql.exec("INSERT INTO log (n, entry) VALUES (?, ?)", entry.n, JSON.stringify(entry));
    this.length++;
    this.tell({ t: "act", entry });
    if (this.length % 20 === 1) await this.ctx.storage.setAlarm(Date.now() + KEEP_FOR);
  }

  /** Lets a computer play for someone who has gone, until they return. */
  private async standIn(message: Record<string, unknown>): Promise<void> {
    const table = this.table!;
    if (!table.started || !isWhole(message.seat, 0, 3)) return;
    const seat = table.seats[message.seat];
    if (seat.kind !== PERSON || this.present().has(message.seat)) return;
    seat.standIn = true;
    await this.save(KEEP_FOR);
    this.tellSeats();
  }

  /**
   * A fresh game in the same room, once every person in it has asked. Asking a
   * second time means going on without those who have left.
   */
  private async playAgain(seat: number): Promise<void> {
    const table = this.table!;
    if (!table.started || this.length === 0) return;
    const insists = table.again.includes(seat);
    if (!insists) table.again.push(seat);
    let missing = [0, 1, 2, 3].filter((i) => {
      const s = table.seats[i];
      return s.kind === PERSON && !s.standIn && !table.again.includes(i);
    });
    const here = this.present();
    if (insists && !missing.some((i) => here.has(i))) {
      for (const i of missing) table.seats[i].standIn = true;
      missing = [];
    }
    const everyone = missing.length === 0;
    if (everyone) {
      table.again = [];
      this.ctx.storage.sql.exec("DELETE FROM log");
      this.length = 0;
    }
    await this.save(KEEP_FOR);
    this.tellSeats();
    if (everyone) this.tellStart();
  }

  /** Before the game starts, leaving frees the seat for someone else. */
  private async leave(socket: WebSocket, seat: number): Promise<void> {
    const table = this.table!;
    if (!table.started) {
      if (seat === table.owner) {
        await this.alarm();
        return;
      }
      table.seats[seat].key = null;
      await this.save(KEEP_EMPTY_FOR);
    }
    socket.serializeAttachment({ seat: -1, since: Date.now(), count: 0 } satisfies Attached);
    socket.close(1000, "bye");
    this.tellSeats();
  }

  private maybeStart(): boolean {
    const table = this.table!;
    if (table.started || table.seats.some((s) => s.kind === PERSON && !s.key)) return false;
    table.started = true;
    return true;
  }

  private present(leaving?: WebSocket): Set<number> {
    const here = new Set<number>();
    for (const socket of this.ctx.getWebSockets()) {
      if (socket !== leaving && socket.readyState === WebSocket.OPEN && seatOf(socket) >= 0) here.add(seatOf(socket));
    }
    return here;
  }

  /** The one device that plays the computer seats. */
  private driver(leaving?: WebSocket): number {
    return Math.min(9, ...this.present(leaving));
  }

  private seating(leaving?: WebSocket) {
    const here = this.present(leaving);
    return {
      seats: this.table!.seats.map((s, i) => ({ kind: s.kind, taken: s.key !== null, here: here.has(i), stand_in: s.standIn })),
      driver: this.driver(leaving),
      again: this.table!.again,
    };
  }

  private tellSeats(leaving?: WebSocket): void {
    if (this.table) this.tell({ t: "seats", ...this.seating(leaving) }, leaving);
  }

  private tellStart(): void {
    this.tell({ t: "start" });
  }

  private tell(message: object, except?: WebSocket): void {
    const text = JSON.stringify(message);
    for (const socket of this.ctx.getWebSockets()) {
      if (socket === except || seatOf(socket) < 0) continue;
      try {
        socket.send(text);
      } catch {
        // It is closing. The close handler tells the others.
      }
    }
  }

  private refuse(socket: WebSocket, error: string): void {
    send(socket, { t: "error", error });
    socket.close(4000, error);
  }

  private entries(): Entry[] {
    return [...this.ctx.storage.sql.exec<{ entry: string }>("SELECT entry FROM log ORDER BY n")].map((row) => JSON.parse(row.entry));
  }

  private count(): number {
    return this.ctx.storage.sql.exec<{ c: number }>("SELECT COUNT(*) AS c FROM log").one().c;
  }

  private async save(keepFor: number): Promise<void> {
    await this.ctx.storage.put("table", this.table);
    await this.ctx.storage.setAlarm(Date.now() + keepFor);
  }
}

function send(socket: WebSocket, message: object): void {
  try {
    socket.send(JSON.stringify(message));
  } catch {
    // Already gone.
  }
}

function seatOf(socket: WebSocket): number {
  return (socket.deserializeAttachment() as Attached | null)?.seat ?? -1;
}

function isWhole(value: unknown, low: number, high: number): value is number {
  return typeof value === "number" && Number.isInteger(value) && value >= low && value <= high;
}

/** Every shell is a fair fall. No mouths showing counts double. */
function throwShells(shells: number): number {
  let up = 0;
  for (const byte of crypto.getRandomValues(new Uint8Array(shells))) up += byte & 1;
  return up || shells * 2;
}

function readSeats(wanted: unknown): Seat[] | null {
  const kinds = (wanted as { seats?: unknown } | null)?.seats;
  if (!Array.isArray(kinds) || kinds.length !== 4 || !kinds.every((k) => isWhole(k, 0, 4))) return null;
  const people = kinds.filter((k) => k === PERSON).length;
  if (people < 1 || kinds.filter((k) => k !== NOBODY).length < 2) return null;
  return kinds.map((kind) => ({ kind, key: null, standIn: false }));
}

function readRules(wanted: unknown): Table["rules"] {
  const given = ((wanted as { rules?: unknown } | null)?.rules ?? {}) as Record<string, unknown>;
  const rules: Table["rules"] = { board_size: given.board_size === 7 ? 7 : 5 };
  for (const name of RULES) {
    rules[name] = typeof given[name] === "boolean" ? given[name] : ["kadi_required", "three_bonus_forfeit", "exact_finish"].includes(name);
  }
  return rules;
}

function newToken(): string {
  return hex(crypto.getRandomValues(new Uint8Array(20)));
}

async function fingerprint(token: string): Promise<string> {
  return hex(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token))));
}

function hex(bytes: Uint8Array): string {
  return [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("");
}
