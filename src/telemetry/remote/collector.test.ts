import { describe, it, expect } from "vitest";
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
  setItem(k: string, v: string) { this.data.set(k, v); }
  removeItem(k: string) { this.data.delete(k); }
}
function harness() {
  const storage = new Memory();
  let time = Date.parse("2026-11-20T00:00:00Z"), id = 0;
  let online = true, user: string | null = null;
  let enabled = false, epoch = 0, authCalls = 0;
  const sent: BattleRecord[] = [], records = new Map<string, BattleRecord>();
  const transport: TelemetryTransport = {
    async session(create) { authCalls++; if (!online) throw Error("offline"); if (create) user ??= "user1"; return user; },
    async consent() { if (!online) throw Error("offline"); return { enabled, epoch }; },
    async set(value, remove) { if (!online) throw Error("offline"); enabled = value; epoch++; if (remove) sent.length = 0; return { enabled, epoch }; },
    async save(e, record) { if (!online || e !== epoch || !enabled) throw Error("rejected"); sent.push(structuredClone(record)); },
  };
  const env = { storage: () => storage, transport, records: () => [...records.values()], now: () => time, id: () => `id-${++id}` };
  const collector = new Collector(env);
  const seen = new Set<string>();
  const controller = () => new BattleController(createBattle(7), 7, {
    id: env.id, now: env.now, sessionId: "session", buildId: "test", notify: () => {},
    save(record) {
      records.set(record.battle_id, structuredClone(record));
      collector.observe(record, !seen.has(record.battle_id)); seen.add(record.battle_id);
    },
  });
  return { collector, storage, transport, sent, records, controller, env,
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
    h.transport.save = async (epoch, record, userId) => { await wait; await save(epoch, record, userId); };
    const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
    await h.collector.change(true, true); release(); await tick();
    expect(h.sent).toHaveLength(0);
  });
  it("送信中の新しいトリガーをまとめ、古いスナップショットを後から送らない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const save = h.transport.save;
    let release!: () => void;
    const wait = new Promise<void>(resolve => { release = resolve; });
    h.transport.save = async (e, r, userId) => { await wait; await save(e, r, userId); };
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
it("認証・同意登録の失敗は成功表示せず、プレイ可能な回答済みOFFにする", async () => {
  const h = harness(); h.offline(); await h.collector.change(true, false);
  expect(h.collector.state).toMatchObject({ answered: true, enabled: false, busy: false });
  const game = h.controller(); game.dispatch({ type: "end-turn", manaIds: [] });
  expect(game.state.turn).toBe("boss"); expect(h.sent).toHaveLength(0);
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
