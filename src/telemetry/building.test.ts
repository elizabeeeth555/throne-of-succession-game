import { expect, it } from "vitest";
import { createBattle, deckOf } from "../battle/engine";
import { BUILDING_CARDS } from "../battle/buildingRules";
import { BattleController } from "./recorder";
import { validateRecord } from "./validation";
import { LogStorage, type StoragePort } from "./storage";
import { analyze } from "./analysis";
import type { BattleRecord } from "./events";
import type { Color, ManaColor } from "../battle/types";
import { applyBattleAction, type BattleAction } from "../app/applyBattleAction";
import { legalCardActions } from "../battle/legalActions";
class Disk implements StoragePort {
  data = new Map<string, string>();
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
    this.data.set(k, v);
  }
  removeItem(k: string) {
    this.data.delete(k);
  }
}
let count = 0;
function harness(
  ids = ["tune", "parry", "slash", "guard", "reorganize"],
  disk = new Disk(),
) {
  const deck = ids.map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
  const bag: Color[] = [
    "red",
    "red",
    "red",
    "blue",
    "blue",
    "blue",
    "yellow",
    "yellow",
    "yellow",
  ];
  const s = createBattle(7, {
    player: { deck, initialBag: bag, name: "英雄", building: true },
    boss: { deck, initialBag: bag, name: "王", building: true },
  });
  const store = new LogStorage(() => disk),
    prefix = ++count;
  let id = 0,
    record: BattleRecord | undefined;
  const c = new BattleController(s, 7, {
    id: () => `${prefix}-${++id}`,
    now: () => 100000,
    sessionId: "test",
    buildId: "building",
    save: (r) => {
      record = structuredClone(r);
      store.save(r);
    },
    notify() {},
  });
  const mana = (colors: ManaColor[]) => {
    c.state[c.state.turn].mana = colors.map((color, i) => ({
      id: 100 + i,
      color,
      old: false,
    }));
  };
  const play = (
    name: string,
    selectedMana?: number[],
    options?: import("../battle/types").EffectChoice,
  ) =>
    c.dispatch({
      type: "play-card",
      cardIndex: deckOf(c.state).findIndex((card) => card.id === name),
      selectedMana,
      options,
    });
  const pass = (ids: number[] = []) => {
    c.dispatch({ type: "end-turn", manaIds: ids });
    if (c.state.phase === "drawing" && !c.state.result)
      c.dispatch({ type: "boss-step" });
  };
  return { c, store, disk, mana, play, pass, record: () => record! };
}
it.each(["player", "boss"] as const)(
  "%sのターン開始時爆発による決着を一度だけ記録し、次のturn_startedを出さない",
  (side) => {
    const h = harness();
    if (side === "player") h.pass();
    const victim = h.c.state[side];
    victim.hp = 1;
    if (side === "boss")
      victim.drawn = [{ id: 999, color: "bomb", old: false }];
    else {
      victim.bag = ["bomb", "red", "blue"];
      victim.bagSlots = [0, 1, 3];
      h.c.state.seed = 0;
    }
    h.pass();
    expect(h.c.state.result).toBe(side === "player" ? "boss" : "player");
    const record = h.record();
    expect(record.events.slice(-2).map((e) => e.event_type)).toEqual([
      "turn_ended",
      "battle_finished",
    ]);
    expect(validateRecord(record)).toEqual([]);
    const last = record.events.at(-1)!;
    if (last.event_type !== "battle_finished") throw Error("finish");
    expect(last.payload.side).toBe(side);
    expect(last.payload.draw_effects![0]).toMatchObject({ side, hpDamage: 1 });
    const invalid = structuredClone(record),
      e = invalid.events.at(-1)!;
    if (e.event_type === "battle_finished") delete e.payload.draw_effects;
    expect(validateRecord(invalid).length).toBeGreaterThan(0);
  },
);
it("追加抽選中の自爆はcard_played→battle_finishedの順で、消費・変色・枠消失を記録する", () => {
  const h = harness();
  h.mana(["yellow", "blue"]);
  h.c.state.player.bag = ["bomb"];
  h.c.state.player.bagSlots = [0];
  h.c.state.player.hp = 1;
  h.play("tune", [100], { targetId: 101, color: "red" });
  expect(
    h
      .record()
      .events.slice(-2)
      .map((e) => e.event_type),
  ).toEqual(["card_played", "battle_finished"]);
  const e = h.record().events.at(-2)!;
  if (e.event_type !== "card_played") throw Error("card");
  expect(e.payload.effects!.drawn[0].color).toBe("bomb");
  expect(e.payload.effects!.bombs![0].hpDamage).toBe(1);
  expect(validateRecord(h.record())).toEqual([]);
});
it("受け流しのボス追加1枠は予告1＋通常追加2から区別して保存できる", () => {
  const h = harness();
  h.pass();
  h.mana(["blue"]);
  h.play("parry");
  h.pass();
  h.mana(["red"]);
  h.play("slash");
  h.pass();
  const e = h.record().events.at(-1)!;
  if (e.event_type !== "turn_started") throw Error("start");
  expect(e.payload.side).toBe("boss");
  expect(e.payload.drawn).toHaveLength(4);
  expect(e.payload.reserved).toHaveLength(1);
  expect(e.payload.additional).toHaveLength(2);
  expect(e.payload.bonus_drawn).toHaveLength(1);
  expect(validateRecord(h.record())).toEqual([]);
});
it("爆弾5ダメージの非致死ログを保存・出力でき、旧2ダメージも読み取り可能なままにする", () => {
  const h = harness();
  h.pass();
  h.c.state.player.bag = ["bomb", "red", "blue"];
  h.c.state.player.bagSlots = [0, 1, 3];
  h.c.state.seed = 0;
  h.pass();
  const record = h.record(), event = record.events.at(-1)!;
  if (event.event_type !== "turn_started") throw Error("start");
  expect(event.payload.actor_state.hp).toBe(35);
  expect(event.payload.draw_effects![0].hpDamage).toBe(5);
  expect(validateRecord(record)).toEqual([]);
  expect(h.store.exportBundle().battles[0].errors).toEqual([]);
  // 旧仕様の2ダメージ相当の証跡でも、同じschema_version=1を受理する。
  const old = structuredClone(record), oldEvent = old.events.at(-1)!;
  if (oldEvent.event_type !== "turn_started") throw Error("start");
  oldEvent.payload.actor_state.hp = 38;
  oldEvent.payload.draw_effects![0].hpDamage = 2;
  expect(validateRecord(JSON.parse(JSON.stringify(old)))).toEqual([]);
  const invalid = structuredClone(record), invalidEvent = invalid.events.at(-1)!;
  if (invalidEvent.event_type !== "turn_started") throw Error("start");
  invalidEvent.payload.draw_effects![0].hpDamage = 6;
  expect(validateRecord(invalid).length).toBeGreaterThan(0);
});
it("白の保存・旧新・支払い色を記録し、指定が欠損した白払いは正常ログとして扱わない", () => {
  const h = harness();
  h.mana(["white"]);
  h.pass([100]);
  h.pass();
  h.play("slash", [100], { whiteColors: { 100: "red" } });
  const record = h.record(),
    e = record.events.at(-1)!;
  if (e.event_type !== "card_played") throw Error("card");
  expect(e.payload.consumed).toEqual([{ id: 100, color: "white", old: true }]);
  expect(validateRecord(record)).toEqual([]);
  const invalid = structuredClone(record),
    last = invalid.events.at(-1)!;
  if (last.event_type === "card_played")
    last.payload.effects!.options.whiteColors = {};
  expect(validateRecord(invalid).length).toBeGreaterThan(0);
});
it("爆弾・白を含む複数戦をローカル保存・JSON往復・集計でき、爆弾枠を保存可能マナ数へ混ぜない", () => {
  const disk = new Disk(),
    h = harness(undefined, disk);
  h.pass();
  h.c.state.player.bag = ["bomb", "red", "blue"];
  h.c.state.player.bagSlots = [0, 1, 3];
  h.c.state.seed = 0;
  h.pass();
  expect(h.c.state.player.mana).toHaveLength(2);
  const started = h.record().events.at(-1)!;
  if (started.event_type !== "turn_started") throw Error("start");
  expect(started.payload.bags.player).toMatchObject({ white: 0, bomb: 0 });
  h.pass(h.c.state.player.mana.map((m) => m.id));
  const death = harness(undefined, disk);
  death.c.state.boss.hp = 1;
  death.c.state.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  death.pass();
  const white = harness(undefined, disk);
  white.mana(["white"]);
  white.play("slash", [100], { whiteColors: { 100: "red" } });
  const bundle = white.store.exportBundle();
  expect(bundle.battles).toHaveLength(3);
  expect(bundle.battles.every((b) => b.errors.length === 0)).toBe(true);
  expect(JSON.parse(JSON.stringify(bundle)).battles).toHaveLength(3);
  const a = analyze({
    ...bundle,
    battles: bundle.battles.filter((b) => b.battle_id === h.record().battle_id),
  });
  expect(a.invalid).toBe(0);
  const group = a.groups[0];
  expect(group.sides.player.carry_rate).toMatchObject({
    numerator: 2,
    denominator: 5,
  });
});
it("構築戦闘の計測ON/OFFは固定シードで全確定状態が一致し、AI試算を記録しない", () => {
  const h = harness(["slash", "tune", "branch", "bombard", "reorganize"]);
  let plain = structuredClone(h.c.state);
  for (let step = 0; step < 600 && !plain.result; step++) {
    let action: BattleAction;
    if (plain.turn === "boss") action = { type: "boss-step" };
    else {
      const card = legalCardActions(plain).next().value;
      action = card
        ? {
            type: "play-card",
            cardIndex: card.cardIndex,
            selectedMana: card.manaIds,
            options: card.options,
          }
        : {
            type: "end-turn",
            manaIds: plain.player.mana
              .filter((m) => !m.old)
              .slice(0, 2)
              .map((m) => m.id),
          };
    }
    const before = plain;
    plain = applyBattleAction(plain, action);
    h.c.dispatch(action);
    expect(h.c.state).toEqual(plain);
    if (
      before.turn === plain.turn &&
      plain[plain.turn].used.length > before[before.turn].used.length
    )
      expect(h.record().events.at(-1)?.event_type).toBe(
        plain.result ? "battle_finished" : "card_played",
      );
  }
  expect(plain.result).not.toBeNull();
  const record = h.record();
  expect(validateRecord(record)).toEqual([]);
  expect(
    record.events.filter((e) => e.event_type === "battle_finished"),
  ).toHaveLength(1);
});
