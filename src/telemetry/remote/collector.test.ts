import { afterEach, describe, it, expect, vi } from "vitest";
import { Collector, REMOTE_PREFIX, RETRY_MS, MAX_BYTES } from "./collector";
import type { TelemetryTransport } from "./client";
import type { BattleRecord } from "../events";
import { BattleController } from "../recorder";
import type { BattleAction } from "../../app/applyBattleAction";
import { createBattle } from "../../battle";

class Memory {
  data = new Map<string, string>();
  get length() { return this.data.size; }
  key(i: number) { return [...this.data.keys()][i] ?? null; }
  getItem(k: string) { return this.data.get(k) ?? null; }
  failSet: (key: string, value: string) => boolean = () => false;
  failRemove: (key: string) => boolean = () => false;
  setItem(k: string, v: string) {
    if (this.failSet(k, v)) throw Error("storage write denied");
    this.data.set(k, v);
  }
  removeItem(k: string) {
    if (this.failRemove(k)) throw Error("storage remove denied");
    this.data.delete(k);
  }
}
function harness() {
  const storage = new Memory();
  let time = Date.parse("2026-11-20T00:00:00Z"), id = 0;
  let online = true, user: string | null = null;
  let enabled = false, epoch = 0, authCalls = 0;
  const sent: BattleRecord[] = [], records = new Map<string, BattleRecord>();
  const stored = new Map<string, BattleRecord>();
  const transport: TelemetryTransport = {
    async session(create) { authCalls++; if (!online) throw Error("offline"); if (create) user ??= "user1"; return user; },
    async consent() { if (!online) throw Error("offline"); return { enabled, epoch }; },
    async set(value, remove) { if (!online) throw Error("offline"); enabled = value; epoch++; if (remove) { sent.length = 0; stored.clear(); } return { enabled, epoch }; },
    async save(e, record, _userId, canSend) { if (!canSend()) return; if (!online || e !== epoch || !enabled) throw Error("rejected"); sent.push(structuredClone(record)); stored.set(record.battle_id, structuredClone(record)); },
  };
  let consentWork = Promise.resolve();
  const withConsentLock = (work: () => Promise<void>) => {
    const next = consentWork.then(work);
    consentWork = next.catch(() => {});
    return next;
  };
  const env = { withConsentLock, storage: () => storage, transport, records: () => [...records.values()], now: () => time, id: () => `id-${++id}` };
  const collector = new Collector(env);
  const seen = new Set<string>();
  const controller = () => new BattleController(createBattle(7), 7, {
    id: env.id, now: env.now, sessionId: "session", buildId: "test", notify: () => {},
    save(record) {
      records.set(record.battle_id, structuredClone(record));
      collector.observe(record, !seen.has(record.battle_id)); seen.add(record.battle_id);
    },
  });
  return { collector, storage, transport, sent, stored, records, controller, env,
    offline: () => { online = false; }, online: () => { online = true; },
    advance: (ms: number) => { time += ms; },
    user: (value: string) => { user = value; }, authCalls: () => authCalls,
    serverStop: () => { enabled = false; epoch++; },
  };
}
const tick = async () => { await new Promise(resolve => setTimeout(resolve, 0)); };

describe("TEL-002 同意・スナップショット", () => {
  it("未回答・初回非同意では認証せず、回答を復元しても送信しない", async () => {
    const h = harness(); await h.collector.refresh();
    expect(h.collector.state.answered).toBe(false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
    await h.collector.decline(); await h.collector.refresh();
    expect(h.collector.state).toMatchObject({ answered: true, enabled: false });
    expect(h.authCalls()).toBe(0); expect(h.sent).toHaveLength(0);
  });
  it("サーバー確認後の新戦闘だけ対象、プレイヤー終了と決着のみ送信", async () => {
    const h = harness(), old = h.controller();
    await h.collector.change(true, false);
    old.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.sent).toHaveLength(0);
    const game = h.controller(); expect(h.sent).toHaveLength(0);
    game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.sent).toHaveLength(1);
    expect(h.sent[0].events.some(e => e.event_type === "turn_ended" && e.payload.side === "player")).toBe(true);
    game.dispatch({ type: "boss-step" }); await tick(); expect(h.sent).toHaveLength(1);
    const before = game.state;
    game.dispatch({ type: "play-card", cardIndex: 999 }); await tick();
    expect(game.state).toBe(before); expect(h.sent).toHaveLength(1);
  });
  it("通信失敗から再接続で最新ローカルスナップショットを再送、戦闘は続く", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); h.offline();
    game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(game.state.turn).toBe("boss"); expect(h.sent).toHaveLength(0);
    expect(h.collector.state.message).toContain("送信失敗");
    game.dispatch({ type: "boss-step" });
    h.online(); await h.collector.refresh();
    expect(h.sent).toHaveLength(1);
    expect(h.sent[0]).toEqual([...h.records.values()][0]);
  });
  it("古いログ・別ユーザー・別世代・7日期限・容量超過は送らない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    h.sent.length = 0;
    const record = [...h.records.values()][0], key = REMOTE_PREFIX + "battle." + record.battle_id;
    const original = h.storage.getItem(key)!;
    for (const patch of [{ userId: "other" }, { epoch: 999 }, { retryUntil: h.env.now() }, { battleId: "other" }]) {
      h.storage.setItem(key, JSON.stringify({ ...JSON.parse(original), ...patch }));
      await h.collector.retry(); expect(h.sent).toHaveLength(0);
    }
    h.storage.removeItem(key); await h.collector.retry(); expect(h.sent).toHaveLength(0);
    h.storage.setItem(key, original);
    record.issues.push("x".repeat(MAX_BYTES)); h.records.set(record.battle_id, record);
    await h.collector.retry(); expect(h.sent).toHaveLength(0);
    record.issues = []; h.records.set(record.battle_id, record); h.advance(RETRY_MS);
    await h.collector.retry(); expect(h.sent).toHaveLength(0);
  });
  it("オフライン停止を先に永続化し、別インスタンスでも再送より先に処理する", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    h.offline(); await h.collector.change(false, false);
    expect(h.collector.state).toMatchObject({ pending: true, enabled: false });
    expect([...h.storage.data.keys()].some(k => k.includes("pending."))).toBe(true);
    const count = h.sent.length; h.online();
    const restored = new Collector(h.env); await restored.refresh();
    expect(restored.state).toMatchObject({ pending: false, enabled: false, answered: true });
    await restored.retry(); expect(h.sent).toHaveLength(count);
  });
  it.each([[true, true], [false, true], [false, false]])("停止／削除 %s,%s で旧戦闘を失効させる", async (enabled, remove) => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    await h.collector.change(enabled, remove);
    const count = h.sent.length; await h.collector.retry(); expect(h.sent).toHaveLength(count);
    if (enabled) {
      expect(h.collector.state.enabled).toBe(true);
      const next = h.controller(); next.dispatch({ type: "end-turn", manaIds: [] }); await tick();
      expect(h.sent.length).toBe(count + 1);
    }
  });
  it("サーバー側の停止を起動時に勝手に再同意しない", async () => {
    const h = harness(); await h.collector.change(true, false); h.serverStop();
    await h.collector.refresh(); expect(h.collector.state.enabled).toBe(false);
    await h.collector.change(true, false); expect(h.collector.state.enabled).toBe(true);
  });
  it("送信中の削除が完了した後、遅れた旧世代送信を復活させない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const save = h.transport.save;
    let release!: () => void;
    const wait = new Promise<void>(resolve => { release = resolve; });
    h.transport.save = async (...args) => { await wait; await save(...args); };
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
    await h.collector.change(true, true); release(); await tick();
    expect(h.sent).toHaveLength(0);
  });
  it("送信中の新しいトリガーをまとめ、古いスナップショットを後から送らない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const save = h.transport.save;
    let release!: () => void;
    const wait = new Promise<void>(resolve => { release = resolve; });
    h.transport.save = async (...args) => { await wait; await save(...args); };
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
    for (let n = 0; n < 30 && !game.state.result; n++) {
      if (game.state.turn === "player") game.dispatch({ type: "end-turn", manaIds: [] });
      else game.dispatch({ type: "boss-step" });
    }
    release(); await tick();
    expect(h.sent.length).toBeGreaterThanOrEqual(2);
    expect(h.sent.at(-1)!.events.length).toBeGreaterThan(h.sent[0].events.length);
  });
  it("計測ON/OFFで固定シードの戦闘状態が一致する", async () => {
    const on = harness(), off = harness(); await on.collector.change(true, false);
    const a = on.controller(), b = off.controller();
    for (let n = 0; n < 100 && !a.state.result; n++) {
      const action: BattleAction = a.state.turn === "player" ? { type: "end-turn", manaIds: [] } : { type: "boss-step" };
      a.dispatch(action); b.dispatch(action); expect(a.state).toEqual(b.state);
    }
    expect(a.state.result).toBeTruthy();
    await tick();
    expect(on.sent.at(-1)?.events.at(-1)?.event_type).toBe("battle_finished");
    expect(off.sent).toHaveLength(0);
  });
});

it("認証ユーザーが変わった場合は旧ユーザーのログを送らない", async () => {
  const h = harness(); await h.collector.change(true, false);
  const game = h.controller(); h.user("other");
  game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
  expect(h.sent).toHaveLength(0);
});
it("初回同意に失敗したら未回答に戻し、再読込でも同意済み扱いしない", async () => {
  const h = harness(); h.offline(); await h.collector.change(true, false);
  expect(h.collector.state).toMatchObject({ answered: false, enabled: false, busy: false });
  expect(h.collector.state.error).toBe(h.collector.state.message);
  expect(h.storage.getItem(REMOTE_PREFIX + "choice")).toBeNull();
  const restored = new Collector(h.env);
  await restored.refresh();
  expect(restored.state).toMatchObject({ answered: false, enabled: false });
  const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
  expect(game.state.turn).toBe("boss"); expect(h.sent).toHaveLength(0);
  h.online();
  await h.collector.change(true, false);
  expect(h.collector.state).toMatchObject({ answered: true, enabled: true, busy: false, error: null });
});

it("Supabase未設定時は同意未成立と分かるメッセージを表示する", async () => {
  const h = harness();
  const transport: TelemetryTransport = {
    ...h.transport,
    async session() { throw Error("Supabase未設定。外部送信はOFFです。"); },
  };
  const collector = new Collector({ ...h.env, transport });
  await collector.change(true, false);
  expect(collector.state).toMatchObject({ answered: false, enabled: false, busy: false });
  expect(collector.state.message).toContain("Supabase接続設定がありません");
  expect(collector.state.error).toBe(collector.state.message);
});
it("別タブの停止要求が存在する間は旧authorityで送信しない", async () => {
  const h = harness(); await h.collector.change(true, false);
  const game = h.controller(); const other = new Collector(h.env);
  await other.refresh(); h.offline(); await other.change(false, true);
  h.online(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
  expect(h.sent).toHaveLength(0);
  await h.collector.refresh(); expect(h.collector.state.enabled).toBe(false);
});

it("未完了の同意維持削除が停止より後に処理されても収集を再開しない", async () => {
  const h = harness(); await h.collector.change(true, false);
  h.offline(); await h.collector.change(true, true); await h.collector.change(false, false);
  h.online(); await h.collector.refresh();
  expect(h.collector.state).toMatchObject({ enabled: false, pending: false });
  expect(await h.transport.consent("user1")).toMatchObject({ enabled: false });
});


function deferred() {
  let resolve!: () => void;
  const promise = new Promise<void>(done => { resolve = done; });
  return { promise, resolve };
}
function pendingKeys(storage: Memory) {
  return [...storage.data.keys()].filter(key => key.startsWith(REMOTE_PREFIX + "pending."));
}

describe("TEL-002 復元中・複数タブの停止削除競合", () => {
  it.each([[false, false], [false, true], [true, true]])(
    "同意復元の応答待ちに追加した停止・削除 %s,%s を処理し終えてから完了する",
    async (enabled, remove) => {
      const h = harness(); await h.collector.change(true, false);
      const entered = deferred(), release = deferred();
      const consent = h.transport.consent;
      h.transport.consent = async userId => {
        const result = await consent(userId);
        entered.resolve(); await release.promise; return result;
      };
      const refreshing = h.collector.refresh(); await entered.promise;
      const changing = h.collector.change(enabled, remove);
      expect(h.collector.state).toMatchObject({ enabled: false, pending: true, busy: true });
      expect(h.collector.state.message).not.toContain("送信ON");
      release.resolve(); await Promise.all([refreshing, changing]);
      expect(pendingKeys(h.storage)).toHaveLength(0);
      expect(h.collector.state).toMatchObject({ enabled, pending: false, busy: false });
      expect(await consent("user1")).toMatchObject({ enabled, epoch: 2 });
    },
  );
  it("復元時の再送待ちに追加した削除を処理し、旧世代を再送しない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    const entered = deferred(), release = deferred(), save = h.transport.save;
    h.transport.save = async (...args) => { entered.resolve(); await release.promise; await save(...args); };
    const refreshing = h.collector.refresh(); await entered.promise;
    const deleting = h.collector.change(true, true);
    expect(h.collector.state).toMatchObject({ enabled: false, pending: true });
    release.resolve(); await Promise.all([refreshing, deleting]);
    expect(pendingKeys(h.storage)).toHaveLength(0);
    expect(h.sent).toHaveLength(0);
    await h.collector.retry(); expect(h.sent).toHaveLength(0);
    const next = h.controller(); next.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.sent).toHaveLength(1);
  });
  it.each([[true, true], [false, true], [false, false]])(
    "同じ保留要求 %s,%s を1回だけ実行し、遅れた要求で新戦闘を壊さない", async (enabled, remove) => {
    const h = harness(); await h.collector.change(true, false);
    h.offline(); await h.collector.change(enabled, remove); h.online();
    const other = new Collector(h.env);
    const firstCommitted = deferred(), firstResponse = deferred(), lateRequest = deferred();
    const set = h.transport.set; let executions = 0;
    h.transport.set = async (...args) => {
      if (args[0] === enabled && args[1] === remove) {
        executions++;
        if (executions === 1) {
          const result = await set(...args);
          firstCommitted.resolve(); await firstResponse.promise; return result;
        }
        await lateRequest.promise;
      }
      return set(...args);
    };
    const first = h.collector.refresh(); await firstCommitted.promise;
    const second = other.refresh(); await tick();
    expect(other.state).toMatchObject({ pending: true, enabled: false });
    firstResponse.resolve(); await first;
    if (!enabled) await h.collector.change(true, false);
    const next = h.controller(); next.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.stored.size).toBe(1);
    lateRequest.resolve(); await second;
    expect(executions).toBe(1);
    expect(await h.transport.consent("user1")).toMatchObject({ enabled: true, epoch: enabled ? 2 : 3 });
    expect(h.stored.size).toBe(1);
    await h.collector.retry(); expect(h.stored.size).toBe(1);
    expect(pendingKeys(h.storage)).toHaveLength(0);
  });
  it("再同意RPCの応答待ちに別タブが停止・削除しても、後着した再同意で停止を取り消さない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const other = new Collector(h.env); await other.refresh();
    const entered = deferred(), release = deferred(), set = h.transport.set;
    h.transport.set = async (...args) => {
      if (args[0] && !args[1]) { entered.resolve(); await release.promise; }
      return set(...args);
    };
    const consenting = h.collector.change(true, false); await entered.promise;
    const stopping = other.change(false, true); await tick();
    expect(other.state.enabled).toBe(false);
    release.resolve(); await Promise.all([consenting, stopping]);
    await h.collector.refresh();
    expect(await h.transport.consent("user1")).toMatchObject({ enabled: false, epoch: 3 });
    expect(h.collector.state.enabled).toBe(false);
    expect(pendingKeys(h.storage)).toHaveLength(0);
  });
});

it("復元中に追加した停止がオフラインで失敗しても保持し、復帰時は再送より先に処理する", async () => {
  const h = harness(); await h.collector.change(true, false);
  const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
  const entered = deferred(), release = deferred(), consent = h.transport.consent;
  h.transport.consent = async userId => {
    const result = await consent(userId); entered.resolve(); await release.promise; return result;
  };
  const refreshing = h.collector.refresh(); await entered.promise;
  h.offline(); const stopping = h.collector.change(false, true);
  release.resolve(); await Promise.all([refreshing, stopping]);
  expect(pendingKeys(h.storage)).toHaveLength(1);
  expect(h.collector.state).toMatchObject({ pending: true, enabled: false, busy: false });
  h.online(); await h.collector.refresh();
  expect(pendingKeys(h.storage)).toHaveLength(0);
  expect(h.sent).toHaveLength(0);
  expect(await consent("user1")).toMatchObject({ enabled: false, epoch: 2 });
});

it("別タブの停止処理中の明示的な再同意は停止を完了してから実行する", async () => {
  const h = harness(); await h.collector.change(true, false);
  const other = new Collector(h.env); await other.refresh();
  const entered = deferred(), release = deferred(), set = h.transport.set;
  h.transport.set = async (...args) => {
    if (!args[0]) { entered.resolve(); await release.promise; }
    return set(...args);
  };
  const stopping = h.collector.change(false, true); await entered.promise;
  const consenting = other.change(true, false); await tick();
  expect(other.state.enabled).toBe(false);
  release.resolve(); await Promise.all([stopping, consenting]);
  expect(await h.transport.consent("user1")).toMatchObject({ enabled: true, epoch: 3 });
  expect(other.state).toMatchObject({ enabled: true, pending: false });
  expect(pendingKeys(h.storage)).toHaveLength(0);
});

it("タブ間ロック取得に失敗した停止要求を削除せず、成功表示しない", async () => {
  const h = harness(); await h.collector.change(true, false);
  const other = new Collector({ ...h.env, withConsentLock: async () => { throw Error("locks unavailable"); } });
  await other.change(false, true);
  expect(pendingKeys(h.storage)).toHaveLength(1);
  expect(other.state).toMatchObject({ enabled: false, pending: true, busy: false });
  expect(other.state.message).not.toContain("送信ON");
  expect(await h.transport.consent("user1")).toMatchObject({ enabled: true, epoch: 1 });
  await h.collector.refresh();
  expect(pendingKeys(h.storage)).toHaveLength(0);
  expect(await h.transport.consent("user1")).toMatchObject({ enabled: false, epoch: 2 });
});


describe.each(["injected", "native"] as const)("Web Locks安全側判定（%s）", mode => {
  afterEach(() => vi.unstubAllGlobals());
  function lockControl(h: ReturnType<typeof harness>) {
    const lock = h.env.withConsentLock;
    const absent = () => {
      Reflect.deleteProperty(h.env, "withConsentLock");
      vi.stubGlobal("navigator", {});
    };
    const available = () => {
      absent();
      if (mode === "injected") h.env.withConsentLock = lock;
      else vi.stubGlobal("navigator", { locks: { request: (_name: string, work: () => Promise<void>) => lock(work) } });
    };
    const denied = () => {
      absent();
      const reject = async () => { throw Error("Web Locks denied"); };
      if (mode === "injected") h.env.withConsentLock = reject;
      else vi.stubGlobal("navigator", { locks: { request: reject } });
    };
    available();
    return { absent, available, denied };
  }
  it("保留なし・サーバー同意済みでも非対応なら復元せず、新戦闘も送信しない", async () => {
    const h = harness(), locks = lockControl(h);
    await h.collector.change(true, false);
    const old = h.controller(); old.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    h.sent.length = 0; locks.absent();
    expect(pendingKeys(h.storage)).toHaveLength(0);
    expect(await h.transport.consent("user1")).toMatchObject({ enabled: true });
    const restored = new Collector(h.env); await restored.refresh();
    expect(restored.state).toMatchObject({ answered: true, enabled: false, pending: false });
    await restored.retry();
    // 既存インスタンスでも、能力消失後の戦闘を送信対象にしない。
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.collector.state.enabled).toBe(false);
    expect(h.sent).toHaveLength(0);
    expect(h.records.size).toBe(2);
    expect(game.state.turn).toBe("boss");
    const newest = [...h.records.keys()].at(-1)!;
    expect(h.storage.getItem(REMOTE_PREFIX + "battle." + newest)).toBeNull();
  });
  it("送信前のセッション確認中に非対応になったらRPCを開始せずOFFにする", async () => {
    const h = harness(), locks = lockControl(h);
    await h.collector.change(true, false);
    const game = h.controller(), entered = deferred(), release = deferred();
    const session = h.transport.session;
    h.transport.session = async create => {
      const user = await session(create); entered.resolve(); await release.promise; return user;
    };
    game.dispatch({ type: "end-turn", manaIds: [] }); await entered.promise;
    locks.absent(); release.resolve(); await tick();
    expect(h.sent).toHaveLength(0);
    expect(h.collector.state.enabled).toBe(false);
  });
  it("同意復元の応答待ちに非対応になっても送信ONにしない", async () => {
    const h = harness(), locks = lockControl(h);
    await h.collector.change(true, false);
    const consent = h.transport.consent, entered = deferred(), release = deferred();
    h.transport.consent = async user => {
      const result = await consent(user); entered.resolve(); await release.promise; return result;
    };
    const refreshing = h.collector.refresh(); await entered.promise;
    locks.absent(); release.resolve(); await refreshing;
    expect(h.collector.state.enabled).toBe(false);
    expect(h.collector.state.message).not.toContain("送信ON");
  });
  it.each([[false, false], [false, true], [true, true]])(
    "非対応時の停止・削除 %s,%s は保持し、対応復帰後にだけ処理する", async (enabled, remove) => {
      const h = harness(), locks = lockControl(h);
      await h.collector.change(true, false); locks.absent();
      await h.collector.change(enabled, remove);
      expect(h.collector.state).toMatchObject({ enabled: false, pending: true, busy: false });
      expect(pendingKeys(h.storage)).toHaveLength(1);
      expect(await h.transport.consent("user1")).toEqual({ enabled: true, epoch: 1 });
      locks.available(); await h.collector.refresh();
      expect(pendingKeys(h.storage)).toHaveLength(0);
      expect(await h.transport.consent("user1")).toEqual({ enabled, epoch: 2 });
    },
  );
  it("送信済みRPCの応答待ちに非対応になったら後続送信と表示をOFFにする", async () => {
    const h = harness(), locks = lockControl(h);
    await h.collector.change(true, false);
    const game = h.controller(), save = h.transport.save;
    const entered = deferred(), release = deferred();
    h.transport.save = async (...args) => {
      await save(...args); entered.resolve(); await release.promise;
    };
    game.dispatch({ type: "end-turn", manaIds: [] }); await entered.promise;
    locks.absent(); release.resolve(); await tick();
    expect(h.collector.state.enabled).toBe(false);
    // 能力消失前に開始済みの通信を取り消すことはできない。追加分だけを拒否する。
    expect(h.sent).toHaveLength(1);
    await h.collector.retry(); expect(h.sent).toHaveLength(1);
  });
  it("ロック関数が存在しても取得が拒否される場合は復元・送信しない", async () => {
    const h = harness(), locks = lockControl(h);
    await h.collector.change(true, false);
    const game = h.controller();
    locks.denied(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(h.sent).toHaveLength(0);
    expect(h.collector.state.enabled).toBe(false);
    await h.collector.refresh(); expect(h.collector.state.enabled).toBe(false);
  });
});

it("Web Locks非対応でも非同意の通常プレイと端末内記録を維持し、認証しない", async () => {
  vi.stubGlobal("navigator", {});
  try {
    const h = harness(); Reflect.deleteProperty(h.env, "withConsentLock");
    await h.collector.decline(); await h.collector.refresh();
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
    expect(h.collector.state).toMatchObject({ answered: true, enabled: false });
    expect(h.authCalls()).toBe(0); expect(h.sent).toHaveLength(0);
    expect(h.collector.state.message).toBe("送信OFF");
    expect(h.records.size).toBe(1); expect(game.state.turn).toBe("boss");
  } finally { vi.unstubAllGlobals(); }
});


describe("R-002 停止・削除意図の保存失敗", () => {
  it.each([[false, false], [false, true], [true, true]])(
    "FENCE失敗でも同意を先に無効化し、保存済み要求 %s,%s を再読込後に処理する", async (enabled, remove) => {
      const h = harness(); await h.collector.change(true, false);
      h.storage.failSet = key => key === REMOTE_PREFIX + "fence";
      h.offline(); await h.collector.change(enabled, remove);
      expect(h.storage.getItem(REMOTE_PREFIX + "choice")).not.toBe("yes");
      expect(h.collector.state).toMatchObject({ enabled: false, pending: true });
      expect(pendingKeys(h.storage)).toHaveLength(1);
      h.online(); const restored = new Collector(h.env); await restored.refresh();
      expect(restored.state.enabled).toBe(false);
      expect(pendingKeys(h.storage)).toHaveLength(0);
      expect(await h.transport.consent("user1")).toMatchObject({ enabled: false, epoch: 2 });
    },
  );
  it("CHOICEの書込失敗時は古い同意を削除し、未保存要求を処理待ちと表示しない", async () => {
    const h = harness(); await h.collector.change(true, false);
    h.storage.failSet = key => key === REMOTE_PREFIX + "choice";
    await h.collector.change(false, true);
    expect(h.storage.getItem(REMOTE_PREFIX + "choice")).toBeNull();
    expect(h.collector.state).toMatchObject({ enabled: false, pending: false });
    expect(h.collector.state.message).toContain("再操作");
    expect(h.collector.state.message).not.toContain("処理待ち");
    const restored = new Collector(h.env); await restored.refresh();
    expect(restored.state.enabled).toBe(false);
    expect(await h.transport.consent("user1")).toMatchObject({ epoch: 1 });
  });
  it.each([[false, false], [false, true], [true, true]])(
    "PENDINGを保存できなかった %s,%s は再操作を案内し、再読込でも自動送信しない", async (enabled, remove) => {
      const h = harness(); await h.collector.change(true, false);
      const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick(); h.sent.length = 0;
      h.storage.failSet = key => key.startsWith(REMOTE_PREFIX + "pending.");
      await h.collector.change(enabled, remove);
      expect(pendingKeys(h.storage)).toHaveLength(0);
      expect(h.collector.state).toMatchObject({ enabled: false, pending: false, busy: false });
      expect(h.collector.state.message).toContain("再操作");
      expect(h.collector.state.message).not.toContain("処理待ち");
      const restored = new Collector(h.env); await restored.refresh(); await restored.retry();
      expect(restored.state.enabled).toBe(false); expect(h.sent).toHaveLength(0);
      h.storage.failSet = () => false; await h.collector.change(enabled, remove);
      expect(await h.transport.consent("user1")).toEqual({ enabled, epoch: 2 });
    },
  );
  it("Pending保存後の同意維持設定失敗でも要求を保持し、再読込後に削除する", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    h.storage.failSet = (key, value) => key === REMOTE_PREFIX + "choice" && value === "yes";
    await h.collector.change(true, true);
    expect(h.collector.state).toMatchObject({ enabled: false, pending: true });
    expect(pendingKeys(h.storage)).toHaveLength(1);
    const restored = new Collector(h.env); await restored.refresh();
    expect(pendingKeys(h.storage)).toHaveLength(0); expect(h.stored.size).toBe(0);
    expect(restored.state.enabled).toBe(false);
  });
  it("端末の書込・削除が全て不能でも通信できればサーバーを停止して再読込を防御する", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    h.storage.failSet = () => true; h.storage.failRemove = () => true;
    await h.collector.change(false, true);
    expect(h.collector.state).toMatchObject({ enabled: false, pending: false });
    expect(h.collector.state.message).toContain("端末に保存できません");
    expect(h.collector.state.message).toContain("確認済み");
    expect(h.collector.state.message).not.toContain("処理待ち");
    expect(await h.transport.consent("user1")).toEqual({ enabled: false, epoch: 2 });
    expect(h.stored.size).toBe(0);
    const restored = new Collector(h.env); await restored.refresh(); await restored.retry();
    expect(restored.state.enabled).toBe(false);
  });
  it("全書込・削除不能かつオフラインでも、このインスタンスは再操作まで送信を再開しない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const disk = [...h.storage.data];
    h.storage.failSet = () => true; h.storage.failRemove = () => true; h.offline();
    await h.collector.change(false, true);
    expect(h.collector.state).toMatchObject({ enabled: false, pending: false });
    expect(h.collector.state.message).toContain("再操作");
    expect(h.collector.state.message).not.toContain("処理待ち");
    expect([...h.storage.data]).toEqual(disk);
    // 保存先に意図を残せなかった場合、再起動後の保証はできない。同じ画面ではOFFを維持する。
    h.storage.failSet = () => false; h.storage.failRemove = () => false; h.online();
    await h.collector.refresh(); expect(h.collector.state.enabled).toBe(false);
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] }); await tick();
    expect(game.state.turn).toBe("boss"); expect(h.records.size).toBe(1); expect(h.sent).toHaveLength(0);
    await h.collector.change(false, true);
    expect(await h.transport.consent("user1")).toEqual({ enabled: false, epoch: 2 });
  });
});
