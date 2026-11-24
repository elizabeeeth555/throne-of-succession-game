import { describe, expect, it } from "vitest";
import {
  canPlay,
  createBattle,
  deckOf,
  endTurn,
  finishDrawing,
  play,
} from "./engine";
import { CARDS, styleDeck } from "./rules";
import { AI_SEARCH_LIMITS, bossStep, searchBossAction } from "./bossAI";
import { legalCardActions } from "./legalActions";
import { newRun } from "../run";
import { BattleController } from "../telemetry/recorder";
import { validateRecord } from "../telemetry/validation";
import type { BattleRecord } from "../telemetry/events";
import type { Battle, Color, Side } from "./types";

const foe = (side: Side): Side => (side === "player" ? "boss" : "player");
const index = (s: Battle, id: string) =>
  deckOf(s).findIndex((c) => c.id === id);
function mana(s: Battle, colors: Color[]) {
  s[s.turn].mana = colors.map((color, i) => ({
    id: (s.turn === "player" ? 100 : 200) + i,
    color,
    old: false,
  }));
  return s;
}
function setup(side: Side = "player", m1 = false) {
  let s = createBattle(7, {
    player: {
      name: "英雄",
      deck: side === "player" && m1 ? CARDS : styleDeck("護"),
      initialBag: ["red", "blue", "yellow"],
    },
    boss: {
      name: "王",
      deck: side === "boss" && m1 ? CARDS : styleDeck("護"),
      initialBag: ["red", "blue", "yellow"],
    },
  });
  if (side === "boss") s = finishDrawing(endTurn(s, []));
  return s;
}
function use(s: Battle, id: string, ids?: number[]) {
  return play(s, index(s, id), ids);
}

it.each(["red", "blue", "yellow"] as Color[])(
  "M2迎撃は青＋%sの異なる2マナでバリア6・反撃上限8を得る",
  (color) => {
    const s = mana(setup(), ["blue", color]);
    const n = use(s, "intercept", [101, 100]);
    expect(n.player).toMatchObject({
      barrier: 6,
      counter: 8,
      mana: [],
      used: [index(s, "intercept")],
    });
    expect(use(n, "intercept", [100, 101])).toBe(n);
  },
);

it("M2迎撃は青不足・1個だけ・重複ID・不存在IDを拒否して状態を変えない", () => {
  const s = mana(setup(), ["blue", "yellow"]),
    before = structuredClone(s);
  for (const ids of [[100], [100, 100], [100, 999], [101]])
    expect(use(s, "intercept", ids)).toBe(s);
  expect(s).toEqual(before);
  expect(canPlay(mana(setup(), ["blue"]), index(s, "intercept"))).toBe(false);
  expect(canPlay(mana(setup(), ["red", "yellow"]), index(s, "intercept"))).toBe(
    false,
  );
});

describe.each(["player", "boss"] as Side[])("%sのM2迎撃", (side) => {
  it.each([false, true])(
    "防御の前後を問わず全バリアを反撃に使い、敵バリアを残して累計8まで与える guardFirst=%s",
    (guardFirst) => {
      let s = mana(setup(side), ["blue", "blue", "yellow"]);
      if (guardFirst) s = use(s, "guard", [side === "player" ? 101 : 201]);
      s = use(s, "intercept", [
        side === "player" ? 100 : 200,
        side === "player" ? 102 : 202,
      ]);
      if (!guardFirst) s = use(s, "guard", [side === "player" ? 101 : 201]);
      expect(s[side].barrier).toBe(12);
      s = finishDrawing(endTurn(s, []));
      const attacker = foe(side),
        base = attacker === "player" ? 100 : 200;
      s = mana(s, ["blue", "blue", "red", "red"]);
      s = use(s, "intercept", [base, base + 1]);
      s = use(s, "slash", [base + 2]);
      expect(s[attacker]).toMatchObject({ hp: 34, barrier: 6, counter: 8 });
      expect(s[side]).toMatchObject({ hp: 40, barrier: 6, counter: 2 });
      s = use(s, "shieldStrike", [base + 3]); // バリア6なら7ダメージ、残る吸収6のうち反撃は2だけ。
      expect(s[attacker]).toMatchObject({ hp: 32, barrier: 6, counter: 8 });
      expect(s[side]).toMatchObject({ hp: 39, barrier: 0, counter: 0 });
    },
  );
  it("攻撃されなければ反撃せず、バリアと待機は次の自ターン開始時に失効する", () => {
    let s = use(mana(setup(side), ["blue", "yellow"]), "intercept");
    s = finishDrawing(endTurn(s, []));
    expect(s[side]).toMatchObject({ barrier: 6, counter: 8 });
    s = endTurn(s, []);
    expect(s[side]).toMatchObject({ hp: 40, barrier: 0, counter: 0 });
    expect(s[foe(side)].hp).toBe(40);
  });
  it("増幅迎撃はバリア12・上限8、盾打はバリア計算後に＋6して消費しない", () => {
    let s = mana(setup(side), ["yellow", "yellow", "blue", "blue", "red"]);
    const base = side === "player" ? 100 : 200;
    s = use(s, "amplify", [base, base + 1]);
    s = use(s, "intercept", [base + 2, base + 3]);
    expect(s[side]).toMatchObject({ barrier: 12, counter: 8, amp: false });
    const plain = use(s, "shieldStrike", [base + 4]);
    expect(plain[foe(side)].hp).toBe(30); // 4 + 12/2
    s[side].amp = true;
    const amplified = use(s, "shieldStrike", [base + 4]);
    expect(amplified[foe(side)].hp).toBe(24);
    expect(amplified[side]).toMatchObject({
      barrier: 12,
      counter: 8,
      amp: false,
    });
  });
  it("盾打は赤1のみで使用でき、端数切り捨て・0バリアの基本4を維持する", () => {
    let s = mana(setup(side), ["red"]);
    expect(canPlay(s, index(s, "shieldStrike"))).toBe(true);
    expect(use(s, "shieldStrike")[foe(side)].hp).toBe(36);
    s[side].barrier = 7;
    expect(use(s, "shieldStrike")[foe(side)].hp).toBe(33);
    s = mana(s, ["blue"]);
    expect(canPlay(s, index(s, "shieldStrike"))).toBe(false);
    expect(use(s, "shieldStrike")).toBe(s);
  });
});

it.each(["player", "boss"] as Side[])(
  "%sのM1迎撃は青2・バリア8で反撃に敵バリアを適用する",
  (side) => {
    let s = mana(setup(side, true), ["blue", "blue"]);
    expect(
      use(mana(structuredClone(s), ["blue", "yellow"]), "intercept"),
    ).toMatchObject({ [side]: { counter: 0, barrier: 0 } });
    s = use(s, "intercept");
    expect(s[side]).toMatchObject({ barrier: 8, counter: 8 });
    s = finishDrawing(endTurn(s, []));
    s = mana(s, ["red"]);
    s[foe(side)].barrier = 10;
    s = use(s, "slash");
    expect(s[foe(side)]).toMatchObject({ hp: 40, barrier: 4 });
    expect(s[side]).toMatchObject({ hp: 40, barrier: 2, counter: 2 });
    expect(newRun(1).king.deck).toEqual(CARDS);
  },
);

it("M2反撃のHP直撃後に勝敗を判定し、双方HP0なら引き分ける", () => {
  let s = use(mana(setup(), ["blue", "yellow"]), "intercept");
  s = finishDrawing(endTurn(s, []));
  s = mana(s, ["red"]);
  s.boss.amp = true;
  s.boss.barrier = 100;
  s.boss.hp = 5;
  s.player.hp = 2;
  s = use(s, "slash");
  expect(s.player.hp).toBe(0);
  expect(s.boss).toMatchObject({ hp: 0, barrier: 100 });
  expect(s.result).toBe("draw");
  expect(use(s, "guard")).toBe(s);
});

it("吸収が0なら待機があっても反撃は発生しない", () => {
  let s = use(mana(setup(), ["blue", "yellow"]), "intercept");
  s = finishDrawing(endTurn(s, []));
  s = mana(s, ["red"]);
  s.player.barrier = 0;
  s = use(s, "slash");
  expect(s.boss.hp).toBe(40);
  expect(s.player).toMatchObject({ hp: 34, counter: 8 });
});

it("護を継承したボスAIは赤の盾打で合法に勝利し、反撃の貫通も共通エンジンで評価する", () => {
  const s = mana(setup("boss"), ["red"]);
  s.boss.barrier = 6;
  s.player.hp = 7;
  const r = searchBossAction(s);
  expect(r.action).toMatchObject({
    cardIndex: index(s, "shieldStrike"),
    manaIds: [200],
  });
  expect(r.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
  expect(bossStep(s).result).toBe("boss");
  // 反撃の属性は所持デッキでなく、実際の迎撃発動によって設定する。
  let risky = use(mana(setup(), ["blue", "yellow"]), "intercept");
  risky = mana(finishDrawing(endTurn(risky, [])), ["red"]);
  risky.boss.used = deckOf(risky)
    .map((_, i) => i)
    .filter((i) => i !== index(risky, "slash"));
  risky.boss.hp = 5;
  risky.boss.barrier = 100;
  expect(use(risky, "slash").result).toBe("player");
  expect(searchBossAction(risky).action).toBeUndefined();
  expect(bossStep(risky).turn).toBe("player");
  expect(
    [...legalCardActions(mana(setup("boss"), ["blue"]))].some(
      (a) => a.cardIndex === index(s, "shieldStrike"),
    ),
  ).toBe(false);
});

it("D-8の実デッキ・実支払い・敵バリアを減らさない反撃結果を既存v1ログに記録する", () => {
  const s = mana(setup(), ["blue", "yellow"]);
  let record: BattleRecord | undefined,
    id = 0;
  const controller = new BattleController(s, 7, {
    id: () => `guard-${++id}`,
    now: () => 100000,
    sessionId: "test",
    buildId: "d8-test",
    save: (r) => {
      record = structuredClone(r);
    },
    notify() {},
  });
  controller.dispatch({
    type: "play-card",
    cardIndex: index(s, "intercept"),
    selectedMana: [100, 101],
  });
  controller.dispatch({ type: "end-turn", manaIds: [] });
  controller.dispatch({ type: "boss-step" });
  const before = controller.state;
  mana(before, ["red"]);
  before.boss.barrier = 10;
  controller.dispatch({
    type: "play-card",
    cardIndex: index(before, "slash"),
    selectedMana: [200],
  });
  expect(validateRecord(JSON.parse(JSON.stringify(record)))).toEqual([]);
  const event = record!.events.at(-1)!;
  if (event.event_type !== "card_played") throw Error("card event missing");
  expect(event.payload.changes.boss.after).toMatchObject({
    hp: 34,
    barrier: 10,
  });
  expect(event.payload.changes.player.after).toMatchObject({
    hp: 40,
    barrier: 0,
    counter: 2,
  });
  const first = record!.events[0];
  if (first.event_type !== "battle_started") throw Error("start event missing");
  expect(
    first.payload.decks!.player.find((c) => c.id === "intercept"),
  ).toMatchObject({ cost: ["blue", "any"], barrier: 6, counter: 8 });
});
