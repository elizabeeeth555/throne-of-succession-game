import { describe, it, expect } from "vitest";
import { CARDS, createBattle, canPlay, type Battle } from "../battle";
import { applyBattleAction, type BattleAction } from "../app/applyBattleAction";
import { BattleController, type RecorderEnvironment } from "./recorder";
import { type BattleRecord } from "./events";
import {
  LogStorage,
  STORAGE_PREFIX,
  exportJSON,
  type StoragePort,
} from "./storage";
import { validateRecord } from "./validation";
import { analyze } from "./analysis";

class MemoryStorage implements StoragePort {
  data = new Map<string, string>();
  fail = false;
  get length() {
    return this.data.size;
  }
  key(i: number) {
    return [...this.data.keys()][i] ?? null;
  }
  getItem(k: string) {
    return this.data.get(k) ?? null;
  }
  setItem(k: string, v: string) {
    if (this.fail) throw Error("quota");
    this.data.set(k, v);
  }
  removeItem(k: string) {
    this.data.delete(k);
  }
}
function harness(
  seed = 7,
  state = createBattle(seed),
  disk = new MemoryStorage(),
) {
  const store = new LogStorage(() => disk),
    notices: string[] = [];
  let id = 0,
    time = Date.parse("2026-11-19T00:00:00Z");
  const env: RecorderEnvironment = {
    id: () => `test-${seed}-${++id}`,
    now: () => time,
    save: (r) => store.save(r),
    notify: (m) => notices.push(m),
    sessionId: `session-${seed}`,
    buildId: "test-build",
  };
  const controller = new BattleController(state, seed, env);
  return {
    controller,
    store,
    disk,
    env,
    notices,
    clock: (t: number) => {
      time = t;
    },
    advance: (t: number) => {
      time += t;
    },
    record: () =>
      store
        .exportBundle()
        .battles.find((b) => b.battle_id === `test-${seed}-1`)!
        .record as BattleRecord,
  };
}
function action(s: Battle, pass = false): BattleAction {
  if (s.turn === "boss") return { type: "boss-step" };
  const i = [3, 1, 0, 4, 2].find((i) => canPlay(s, i));
  if (i === undefined || pass)
    return {
      type: "end-turn",
      manaIds: s.player.mana
        .filter((m) => !m.old)
        .slice(0, 2)
        .map((m) => m.id),
    };
  if (CARDS[i].id === "amplify") {
    const y = s.player.mana.find((m) => m.color === "yellow")!;
    const other = s.player.mana.find((m) => m.id !== y.id)!;
    return { type: "play-card", cardIndex: i, selectedMana: [y.id, other.id] };
  }
  return { type: "play-card", cardIndex: i };
}
function finish(h: ReturnType<typeof harness>, pass = false) {
  for (let step = 0; step < 800 && !h.controller.state.result; step++) {
    h.advance(1000);
    h.controller.dispatch(action(h.controller.state, pass));
  }
  expect(h.controller.state.result).not.toBe(null);
}
const events = (h: ReturnType<typeof harness>) => h.record().events;

describe("確定イベントと副作用の境界", () => {
  it("固定シード20戦で計測ON/OFFが一致し、順序・完了・AI内部試算を検証する", () => {
    for (let seed = 1; seed <= 20; seed++) {
      const h = harness(seed);
      let plain = createBattle(seed);
      for (let step = 0; step < 800 && !plain.result; step++) {
        const a = action(plain),
          before = h.controller.state,
          oldCount = events(h).length;
        plain = applyBattleAction(plain, a);
        const next = h.controller.dispatch(a);
        expect(next).toEqual(plain);
        const added = events(h).slice(oldCount);
        expect(
          added.filter((e) => e.event_type === "card_played").length,
        ).toBeLessThanOrEqual(1);
        if (a.type === "boss-step") {
          // 同じ旧stateに紐づいたタイマー再評価は採用しない。
          h.controller.dispatch(a, before);
          expect(h.controller.state).toBe(next);
          expect(events(h)).toHaveLength(oldCount + added.length);
        }
      }
      expect(plain.result).not.toBe(null);
      expect(validateRecord(h.record())).toEqual([]);
      expect(
        events(h)
          .slice(-2)
          .map((e) => e.event_type),
      ).toEqual(["card_played", "battle_finished"]);
    }
  });
  it("初期開始→プレイヤー終了→ボスdrawing→actingで1個＋2個を分離する", () => {
    const h = harness();
    expect(events(h).map((e) => e.event_type)).toEqual([
      "battle_started",
      "turn_started",
    ]);
    const first = events(h)[1];
    if (first.event_type !== "turn_started") throw Error();
    expect(first.payload.boss_preview).toHaveLength(1);
    h.controller.dispatch({ type: "end-turn", manaIds: [] });
    expect(events(h).at(-1)?.event_type).toBe("turn_ended");
    const drawing = h.controller.state;
    expect(drawing.phase).toBe("drawing");
    h.controller.dispatch({ type: "boss-step" });
    const start = events(h).at(-1)!;
    if (start.event_type !== "turn_started") throw Error();
    expect(start.payload.reserved).toEqual(first.payload.boss_preview);
    expect(start.payload.additional).toHaveLength(2);
    expect(start.payload.drawn).toEqual([
      ...start.payload.reserved,
      ...start.payload.additional,
    ]);
    expect(start.payload.actor_state).toEqual({
      hp: 40,
      barrier: 0,
      counter: 0,
      amp: false,
    });
  });
  it("無効操作・キャンセル相当の未dispatch・再評価で記録が増えない", () => {
    const h = harness();
    const before = structuredClone(h.record());
    h.controller.dispatch({ type: "play-card", cardIndex: 99 });
    h.controller.dispatch({ type: "convert-mana", manaId: 1, color: "red" });
    expect(h.record()).toEqual(before);
  });
  it("増幅支払い・持ち越し・失効・通常攻撃と反撃差分を保存する", () => {
    const state = createBattle(8);
    state.player.mana = [
      { id: 100, color: "yellow", old: true },
      { id: 101, color: "blue", old: false },
      { id: 102, color: "blue", old: false },
      { id: 103, color: "blue", old: false },
      { id: 104, color: "red", old: true },
    ];
    const h = harness(8, state);
    h.controller.dispatch({
      type: "play-card",
      cardIndex: 3,
      selectedMana: [100, 101],
    });
    let e = events(h).at(-1)!;
    if (e.event_type !== "card_played") throw Error();
    expect(e.payload.consumed.map((m) => m.id)).toEqual([100, 101]);
    expect(e.payload.consumed[0].old).toBe(true);
    expect(e.payload.changes.player.after.amp).toBe(true);
    h.controller.dispatch({ type: "play-card", cardIndex: 4 });
    e = events(h).at(-1)!;
    if (e.event_type !== "card_played") throw Error();
    expect(e.payload.changes.player.after).toEqual({
      hp: 40,
      barrier: 16,
      counter: 16,
      amp: false,
    });
    h.controller.dispatch({ type: "end-turn", manaIds: [] });
    const end = events(h).at(-1)!;
    if (end.event_type !== "turn_ended") throw Error();
    expect(end.payload.discarded).toEqual([
      { id: 104, color: "red", old: true },
    ]);
    h.controller.dispatch({ type: "boss-step" });
    h.controller.state.boss.mana = [{ id: 105, color: "red", old: false }];
    h.controller.dispatch({ type: "play-card", cardIndex: 0 });
    const hit = events(h).at(-1)!;
    if (hit.event_type !== "card_played") throw Error();
    expect(hit.payload.changes.player.after.barrier).toBe(10);
    expect(hit.payload.changes.boss.after.hp).toBe(34);
    h.controller.dispatch({ type: "end-turn", manaIds: [] });
    const start = events(h).at(-1)!;
    if (start.event_type !== "turn_started") throw Error();
    expect(start.payload.actor_state).toEqual({
      hp: 40,
      barrier: 0,
      counter: 0,
      amp: false,
    });
  });
  it("放置も壁時計時間に含み、逆行・不正時計を異常として残す", () => {
    const state = createBattle(12);
    state.boss.hp = 1;
    state.player.mana = [{ id: 100, color: "red", old: false }];
    const h = harness(12, state);
    h.advance(60 * 60 * 1000);
    h.controller.dispatch({ type: "play-card", cardIndex: 0 });
    const end = events(h).at(-1)!;
    if (end.event_type !== "battle_finished") throw Error();
    expect(end.payload.elapsed_ms).toBe(3600000);
    const bad = harness(13, structuredClone(state));
    bad.advance(-10000);
    bad.controller.dispatch({ type: "play-card", cardIndex: 0 });
    const invalid = events(bad).at(-1)!;
    if (invalid.event_type !== "battle_finished") throw Error();
    expect(invalid.payload.elapsed_ms).toBe(null);
    expect(validateRecord(bad.record()).length).toBeGreaterThan(0);
  });
});

describe("永続化・出力・障害", () => {
  it("勝ち・負け・未完了の3戦を保持し再読込相当で一括JSON出力する", () => {
    const disk = new MemoryStorage();
    let winner: ReturnType<typeof harness> | undefined;
    for (let seed = 1; seed < 40; seed++) {
      const h = harness(seed, createBattle(seed));
      finish(h);
      if (h.controller.state.result === "player") {
        winner = h;
        break;
      }
    }
    expect(winner).toBeDefined();
    const store = new LogStorage(() => disk);
    store.save(winner!.record());
    const loser = harness(101, createBattle(101), disk);
    finish(loser, true);
    expect(loser.controller.state.result).toBe("boss");
    const pending = harness(102, createBattle(102), disk);
    const bundle = JSON.parse(exportJSON(new LogStorage(() => disk)));
    expect(bundle.battles).toHaveLength(3);
    expect(
      bundle.battles.map((b: { status: string }) => b.status).sort(),
    ).toEqual(["complete", "complete", "incomplete"]);
    expect(exportJSON(pending.store)).toBe(exportJSON(pending.store));
  });
  it("別タブ相当の保存器は別キーに保存し競合を検出する", () => {
    const disk = new MemoryStorage();
    const a = harness(1, createBattle(1), disk),
      b = harness(2, createBattle(2), disk);
    a.controller.dispatch({ type: "end-turn", manaIds: [] });
    b.controller.dispatch({ type: "end-turn", manaIds: [] });
    expect(new LogStorage(() => disk).exportBundle().battles).toHaveLength(2);
    const key = STORAGE_PREFIX + a.record().battle_id;
    disk.setItem(key, '{"unexpected":true}');
    a.controller.dispatch({ type: "boss-step" });
    expect(a.notices.join()).toContain("保存できません");
    expect(disk.getItem(key)).toBe('{"unexpected":true}');
    expect(a.store.exportBundle().corrupt_records).toHaveLength(1);
  });
  it("容量超過・保存機能無効・生成失敗でも戦闘を止めずメモリの未保存分を出力する", () => {
    const h = harness();
    h.disk.fail = true;
    h.controller.dispatch({ type: "end-turn", manaIds: [] });
    expect(h.controller.state.turn).toBe("boss");
    expect(h.notices.length).toBeGreaterThan(0);
    expect(h.store.exportBundle().battles[0].unsaved).toBe(true);
    h.disk.fail = false;
    h.controller.dispatch({ type: "boss-step" });
    expect(h.store.exportBundle().battles[0].unsaved).toBe(false);
    const unavailable = new LogStorage(() => {
      throw Error("denied");
    });
    expect(unavailable.exportBundle().errors).toHaveLength(1);
    const broken = harness(4);
    broken.env.id = () => {
      throw Error("id failed");
    };
    broken.controller.dispatch({ type: "end-turn", manaIds: [] });
    expect(broken.controller.state.turn).toBe("boss");
    expect(broken.record().issues.length).toBeGreaterThan(0);
  });
  it("破損・重複ID・欠番・欠落項目・JSON生成失敗を検出し自動削除しない", () => {
    const h = harness();
    const original = h.record();
    for (const mutate of [
      (r: BattleRecord) => {
        r.events[1].event_id = r.events[0].event_id;
      },
      (r: BattleRecord) => {
        r.events[1].sequence = 3;
      },
      (r: BattleRecord) => {
        delete (r.events[1].payload as Partial<Record<string, unknown>>).drawn;
      },
    ]) {
      const record = structuredClone(original);
      mutate(record);
      expect(validateRecord(record).length).toBeGreaterThan(0);
    }
    h.disk.setItem(STORAGE_PREFIX + "broken", "not JSON");
    const bundle = h.store.exportBundle();
    expect(bundle.corrupt_records).toHaveLength(1);
    expect(h.disk.length).toBe(2);
    const store = h.store;
    const method = store.exportBundle;
    store.exportBundle = () => {
      throw Error("serialization unavailable");
    };
    expect(() => exportJSON(store)).toThrow();
    store.exportBundle = method;
    expect(h.disk.length).toBe(2);
    h.controller.deleteLogs(h.store);
    expect(h.disk.length).toBe(0);
    h.controller.dispatch({ type: "end-turn", manaIds: [] });
    expect(h.disk.length).toBe(0);
    h.controller.restart(createBattle(8), 8);
    expect(h.disk.length).toBe(1);
  });
});

// 合法カード機会の重複と指標ごとの母集団を、既知のイベント列で確認する。
describe("5指標の母集団", () => {
  it("未完了開始は行動不能率のみ、終了済みターンはカード・保存率にも含める", () => {
    const h = harness();
    h.controller.dispatch({
      type: "end-turn",
      manaIds: h.controller.state.player.mana.slice(0, 2).map((m) => m.id),
    });
    h.controller.dispatch({ type: "boss-step" });
    const bundle = h.store.exportBundle();
    const result = analyze(bundle);
    const g = result.groups[0];
    expect(result.incomplete).toBe(1);
    expect(g.win_rate.rate).toBe(null);
    expect(g.rounds_elapsed).toEqual([]);
    expect(g.sides.player.carry_rate).toEqual({
      numerator: 2,
      denominator: 3,
      rate: 2 / 3,
    });
    expect(g.sides.boss.carry_rate.rate).toBe(null);
    expect(g.sides.boss.unable_rate.denominator).toBe(1);
    expect(analyze(bundle, true).groups).toHaveLength(0);
  });
  it("選択可能機会はターンごとの和集合で、決着ターンはカード率だけに加える", () => {
    const state = createBattle(22);
    state.player.mana = [
      { id: 100, color: "blue", old: false },
      { id: 101, color: "red", old: false },
    ];
    state.boss.hp = 4;
    const h = harness(22, state);
    h.controller.dispatch({ type: "play-card", cardIndex: 2 });
    h.controller.dispatch({ type: "play-card", cardIndex: 0 });
    const g = analyze(h.store.exportBundle()).groups[0];
    expect(g.win_rate).toEqual({ numerator: 1, denominator: 1, rate: 1 });
    expect(g.sides.player.card_usage.slash).toEqual({
      numerator: 1,
      denominator: 1,
      rate: 1,
    });
    expect(g.sides.player.card_usage.guard.denominator).toBe(1);
    expect(g.sides.player.carry_rate.denominator).toBe(0);
    expect(g.rounds_elapsed).toEqual([1]);
  });
  it("引き分けは勝率分母に含み、異常・異なるビルドを分離する", () => {
    const state = createBattle(29);
    state.player.hp = 1;
    state.boss.hp = 1;
    state.boss.barrier = 1;
    state.boss.counter = 1;
    state.player.mana = [{ id: 100, color: "red", old: false }];
    const h = harness(29, state);
    h.controller.dispatch({ type: "play-card", cardIndex: 0 });
    const bundle = h.store.exportBundle();
    expect(analyze(bundle).groups[0].win_rate).toEqual({
      numerator: 0,
      denominator: 1,
      rate: 0,
    });
    expect(analyze(bundle).groups[0].draws).toBe(1);
    const other = harness(30);
    other.env.buildId = "other";
    other.controller.restart(createBattle(30), 30);
    bundle.battles.push(...other.store.exportBundle().battles);
    expect(analyze(bundle).groups).toHaveLength(2);
    bundle.battles[0].status = "invalid";
    expect(analyze(bundle).invalid).toBe(1);
  });
});

it("有効な未完了・行動不能ターンを分母に含み、カードの分母0はnullにする", () => {
  const state = createBattle(4);
  state.player.mana = [{ id: 100, color: "yellow", old: false }];
  const h = harness(4, state);
  const g = analyze(h.store.exportBundle()).groups[0];
  expect(g.sides.player.unable_rate).toEqual({
    numerator: 1,
    denominator: 1,
    rate: 1,
  });
  expect(g.sides.player.card_usage.slash).toEqual({
    numerator: 0,
    denominator: 0,
    rate: null,
  });
  expect(g.sides.player.carry_rate.denominator).toBe(0);
});
it("保存した新規マナと次自ターンでの持ち越し使用をIDとsideで追跡する", () => {
  const state = createBattle(15);
  state.player.mana = [
    { id: 100, color: "red", old: false },
    { id: 101, color: "blue", old: false },
  ];
  const h = harness(15, state);
  h.controller.dispatch({ type: "end-turn", manaIds: [100, 101] });
  h.controller.dispatch({ type: "boss-step" });
  h.controller.dispatch({ type: "end-turn", manaIds: [] });
  const start = events(h).at(-1)!;
  if (start.event_type !== "turn_started") throw Error();
  expect(start.payload.carried.map((m) => m.id)).toEqual([100, 101]);
  expect(start.payload.carried.every((m) => m.old)).toBe(true);
  h.controller.dispatch({ type: "play-card", cardIndex: 0 });
  h.controller.dispatch({ type: "end-turn", manaIds: [] });
  const end = events(h).at(-1)!;
  if (end.event_type !== "turn_ended") throw Error();
  expect(end.payload.discarded.some((m) => m.id === 101 && m.old)).toBe(true);
  const group = analyze(h.store.exportBundle()).groups[0];
  expect(group.sides.player.carried_usage).toEqual({
    numerator: 1,
    denominator: 2,
    rate: 0.5,
  });
  expect(group.sides.boss.carried_usage.denominator).toBe(0);
});
it("保存失敗後の回復もID・連番を再利用せず、別戦闘の重複と必須項目欠落を除外する", () => {
  const h = harness(16);
  const before = events(h).map((e) => e.event_id);
  h.disk.fail = true;
  h.controller.dispatch({ type: "end-turn", manaIds: [] });
  h.disk.fail = false;
  h.controller.dispatch({ type: "boss-step" });
  expect(
    events(h)
      .slice(0, 2)
      .map((e) => e.event_id),
  ).toEqual(before);
  expect(validateRecord(h.record())).toEqual([]);
  const record = structuredClone(h.record());
  const first = record.events[0];
  if (first.event_type !== "battle_started") throw Error();
  delete (first.payload.rules as Partial<typeof first.payload.rules>).hp;
  expect(validateRecord(record).length).toBeGreaterThan(0);
  const second = harness(17),
    bundle = h.store.exportBundle();
  const entry = second.store.exportBundle().battles[0];
  (entry.record as BattleRecord).events[0].event_id = events(h)[0].event_id;
  bundle.battles.push(entry);
  expect(analyze(bundle).invalid).toBe(2);
});
it("同ビルドの異なるルール設定も混ぜずに集計する", () => {
  const h = harness(18),
    other = harness(19);
  const bundle = h.store.exportBundle(),
    entry = other.store.exportBundle().battles[0];
  const first = (entry.record as BattleRecord).events[0];
  if (first.event_type !== "battle_started") throw Error();
  first.payload.rules = { ...first.payload.rules, hp: 50 };
  bundle.battles.push(entry);
  expect(analyze(bundle).groups).toHaveLength(2);
});

it("保存マナの上限は当該戦闘の開始時ルールを使って検証する", () => {
  const h = harness(41);
  h.controller.dispatch({ type: "end-turn", manaIds: [] });
  const record = structuredClone(h.record());
  const first = record.events[0];
  const started = record.events[1];
  const ended = record.events.at(-1);
  if (
    first.event_type !== "battle_started" ||
    started.event_type !== "turn_started" ||
    ended?.event_type !== "turn_ended"
  )
    throw Error("テストのイベント境界が不正");

  // 3個の保存ログは現行上限2では不正だが、当時のルール上限3なら合法。
  ended.payload.saved = structuredClone(started.payload.drawn);
  ended.payload.discarded = [];
  expect(ended.payload.saved).toHaveLength(3);
  expect(validateRecord(record)).toContain("保存マナが不正");

  const futureRule = structuredClone(record);
  const futureStart = futureRule.events[0];
  if (futureStart.event_type !== "battle_started") throw Error();
  futureStart.payload.rules.pool = 3;
  expect(validateRecord(futureRule)).toEqual([]);
});

it("必須項目や先頭イベントが破損していても検証自体は例外を出さない", () => {
  const h = harness(33);
  for (const value of [null, {}, [], { ...h.record(), events: [null] }]) {
    expect(validateRecord(value).length).toBeGreaterThan(0);
  }
  finish(h);
  const broken = structuredClone(h.record());
  (broken.events as unknown[])[0] = null;
  expect(validateRecord(broken).length).toBeGreaterThan(0);
});
