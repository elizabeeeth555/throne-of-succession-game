import { afterEach, describe, expect, it, vi } from "vitest";
import { Collector, REMOTE_PREFIX } from "./collector";
import { SupabaseTransport } from "./client";
import { BattleController } from "../recorder";
import { createBattle } from "../../battle";
import type { BattleRecord } from "../events";

const db = vi.hoisted(() => ({
  auth: { getSession: vi.fn(), signInAnonymously: vi.fn() },
  rpc: vi.fn(), from: vi.fn(),
}));
vi.mock("@supabase/supabase-js", () => ({ createClient: () => db }));
function deferred() {
  let resolve!: () => void;
  const promise = new Promise<void>(done => { resolve = done; });
  return { promise, resolve };
}
function harness() {
  const data = new Map<string, string>(), records = new Map<string, BattleRecord>();
  const store = {
    get length() { return data.size; }, key: (i: number) => [...data.keys()][i] ?? null,
    getItem: (key: string) => data.get(key) ?? null,
    setItem: (key: string, value: string) => { data.set(key, value); },
    removeItem: (key: string) => { data.delete(key); },
  };
  let epoch = 0, enabled = false, id = 0, pauseToken = false;
  const tokenEntered = deferred(), tokenRelease = deferred(), completed = deferred();
  db.auth.getSession.mockImplementation(async () => {
    if (pauseToken) { pauseToken = false; tokenEntered.resolve(); await tokenRelease.promise; }
    return { data: { session: { user: { id: "user1" }, access_token: "test-token" } }, error: null };
  });
  db.rpc.mockImplementation((name, args) => {
    let result: unknown = null;
    if (name === "set_telemetry") { enabled = args.enabled; epoch++; result = { enabled, epoch }; }
    return { setHeader: () => Promise.resolve({ data: result, error: null }) };
  });
  db.from.mockImplementation(() => ({ select: () => ({ setHeader: () => ({
    maybeSingle: async () => ({ data: { enabled, epoch }, error: null }),
  }) }) }));
  const transport = new SupabaseTransport("https://test.invalid", "public-test-key");
  const save = transport.save.bind(transport);
  transport.save = async (...args) => {
    pauseToken = true;
    try { await save(...args); } finally { completed.resolve(); }
  };
  let work = Promise.resolve();
  const env = { storage: () => store, transport, records: () => [...records.values()], now: () => Date.now(),
    id: () => `test-${++id}`, withConsentLock: (run: () => Promise<void>) => {
      const next = work.then(run); work = next.catch(() => {}); return next;
    },
  };
  const collector = new Collector(env);
  const game = () => {
    const seen = new Set<string>();
    return new BattleController(createBattle(7), 7, { id: env.id, now: env.now, sessionId: "test", buildId: "test", notify() {},
      save(record) { records.set(record.battle_id, structuredClone(record)); collector.observe(record, !seen.has(record.battle_id)); seen.add(record.battle_id); },
    });
  };
  return { collector, env, store, records, game, tokenEntered, tokenRelease, completed };
}
afterEach(() => vi.clearAllMocks());
describe("R-001 トークン取得後・RPC直前のCollector判定", () => {
  it.each([[false, false], [false, true], [true, true]])(
    "トークン待機中に別タブで停止・削除 %s,%s を選んだらsave_battleを開始しない", async (enabled, remove) => {
      const h = harness(); await h.collector.change(true, false);
      const game = h.game(); game.dispatch({ type: "end-turn", manaIds: [] }); await h.tokenEntered.promise;
      const other = new Collector(h.env); await other.change(enabled, remove);
      expect(db.rpc.mock.calls.filter(([name]) => name === "save_battle")).toHaveLength(0);
      h.tokenRelease.resolve(); await h.completed.promise;
      expect(db.rpc.mock.calls.filter(([name]) => name === "save_battle")).toHaveLength(0);
    },
  );
  it("別タブで停止要求の保存に失敗しても、保存された非同意をRPC直前に確認する", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.game(); game.dispatch({ type: "end-turn", manaIds: [] }); await h.tokenEntered.promise;
    const setItem = h.store.setItem;
    h.store.setItem = (key, value) => {
      if (key.startsWith(REMOTE_PREFIX + "pending.")) throw Error("quota");
      setItem(key, value);
    };
    const other = new Collector(h.env); await other.change(false, true);
    expect(other.state.message).toContain("再操作");
    h.tokenRelease.resolve(); await h.completed.promise;
    expect(db.rpc.mock.calls.filter(([name]) => name === "save_battle")).toHaveLength(0);
  });
  it("変更がなければ通常送信し、再確認のDB参照を増やさない", async () => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.game(); game.dispatch({ type: "end-turn", manaIds: [] }); await h.tokenEntered.promise;
    h.tokenRelease.resolve(); await h.completed.promise;
    expect(db.rpc.mock.calls.filter(([name]) => name === "save_battle")).toHaveLength(1);
    expect(db.from).not.toHaveBeenCalled();
  });
  it.each(["userId", "epoch"])("トークン待機中に対象メタの%sが不一致になったら送らない", async field => {
    const h = harness(); await h.collector.change(true, false);
    const game = h.game(); game.dispatch({ type: "end-turn", manaIds: [] }); await h.tokenEntered.promise;
    const record = [...h.records.values()][0], key = REMOTE_PREFIX + "battle." + record.battle_id;
    const meta = JSON.parse(h.store.getItem(key)!);
    h.store.setItem(key, JSON.stringify({ ...meta, [field]: field === "epoch" ? 999 : "other" }));
    h.tokenRelease.resolve(); await h.completed.promise;
    expect(db.rpc.mock.calls.filter(([name]) => name === "save_battle")).toHaveLength(0);
  });
});
