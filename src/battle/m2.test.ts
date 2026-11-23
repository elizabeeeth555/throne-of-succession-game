import { describe, expect, it } from "vitest";
import { createBattle, play, endTurn, finishDrawing, deckOf } from "./engine";
import { CARDS, M2_CARDS, STYLES, styleDeck, type Style } from "./rules";
import { legalCardActions } from "./legalActions";
import { searchBossAction, bossStep, AI_SEARCH_LIMITS } from "./bossAI";
import { chooseStyle, newRun, nextHero, settleRun, previewStyle } from "../run";
import { BattleController } from "../telemetry/recorder";
import { validateRecord } from "../telemetry/validation";
import type { BattleRecord } from "../telemetry/events";
import type { Color, Mana } from "./types";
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
function setup(style: Style = "力") {
  const s = createBattle(7, {
    player: { name: "英雄", deck: styleDeck(style), initialBag: bag },
    boss: { name: "王", deck: CARDS, initialBag: bag },
  });
  return s;
}
function tokens(colors: Color[]): Mana[] {
  return colors.map((color, i) => ({ id: 100 + i, color, old: false }));
}
const index = (id: string, s = setup()) =>
  deckOf(s).findIndex((c) => c.id === id);
describe("M2カードと選択合法性", () => {
  it("M1とM2の重撃・迎撃を陣営別に保持する", () => {
    const s = setup();
    expect(deckOf(s)[2].damage).toBe(14);
    expect(deckOf(s, "boss")[1].damage).toBe(12);
    expect(styleDeck("護")[2]).toMatchObject({
      cost: ["blue", "red"],
      barrier: 4,
      counter: 8,
    });
    expect(Object.values(STYLES).every((d) => d.length === 5)).toBe(true);
  });
  it.each([false, true])(
    "点火は元の物理IDと保存資格を維持する old=%s",
    (old) => {
      let s = setup();
      s.player.mana = tokens(["yellow", "red", "red"]);
      s.player.mana[1].old = old;
      s = play(s, index("ignite", s), [100]);
      const before = s;
      expect(play(s, index("heavy", s), [101, 102])).toBe(s);
      expect(play(s, index("heavy", s), [101, 102], { returnId: 999 })).toBe(s);
      s = play(s, index("heavy", s), [101, 102], { returnId: 101 });
      expect(s.boss.hp).toBe(23);
      expect(s.player.mana).toEqual([{ id: 101, color: "red", old }]);
      expect(s.lastAction!.paid.map((m) => m.id)).toEqual([101, 102]);
      expect(before.player.mana).toHaveLength(2);
      expect(endTurn(s, [101]) === s).toBe(old);
    },
  );
  it("点火は増幅など攻撃以外でも消費し、赤1個は自動返却する", () => {
    let s = setup();
    s.player.mana = tokens(["yellow", "yellow", "red"]);
    s = play(s, index("ignite", s), [100]);
    s = play(s, index("amplify", s), [101, 102]);
    expect(s.player.amp).toBe(true);
    expect(s.player.ignition).toBe(false);
    expect(s.player.mana[0].id).toBe(102);
  });
  it("調律は支払い以外の別色だけ許可し、増幅と加算、保存後は色だけ残す", () => {
    let s = setup("技");
    s.player.mana = tokens(["yellow", "blue", "yellow"]);
    expect(
      play(s, index("tune", s), [100], { targetId: 100, color: "red" }),
    ).toBe(s);
    expect(
      play(s, index("tune", s), [100], { targetId: 101, color: "blue" }),
    ).toBe(s);
    s = play(s, index("tune", s), [100], { targetId: 101, color: "red" });
    s.player.amp = true;
    const attacked = play(s, index("slash", s), [101]);
    expect(attacked.boss.hp).toBe(26);
    const saved = endTurn(s, [101]);
    expect(saved.player.pool[0]).toEqual({ id: 101, color: "red", old: false });
  });
  it.each(["red", "blue", "yellow"] as Color[])(
    "分岐術 %s の基礎値と増幅加算",
    (color) => {
      let s = setup("技");
      s.player.mana = tokens(["yellow", color]);
      s.player.amp = true;
      s.player.mana[1].tuned = true;
      s = play(s, index("branch", s), [100, 101]);
      expect(s.boss.hp).toBe(
        40 - (color === "red" ? 17 : color === "yellow" ? 11 : 0),
      );
      expect(s.player.barrier).toBe(
        color === "blue" ? 17 : color === "yellow" ? 11 : 0,
      );
      expect(s.lastAction!.drawn).toHaveLength(color === "yellow" ? 1 : 0);
      if (color === "yellow")
        expect(endTurn(s, [s.player.mana[0].id])).not.toBe(s);
    },
  );
  it("剥奪は敵プールだけを対象にし、空の場合はバリアを強化する", () => {
    let s = setup("技");
    s.player.mana = tokens(["yellow", "blue"]);
    s.boss.pool = [{ id: 999, color: "red", old: false }];
    expect(
      play(s, index("deprive", s), [100, 101], {
        targetId: s.boss.drawn[0].id,
      }),
    ).toBe(s);
    const n = play(s, index("deprive", s), [100, 101], { targetId: 999 });
    expect(n.boss.pool).toHaveLength(0);
    expect(n.player.barrier).toBe(0);
    s.boss.pool = [];
    s.player.amp = true;
    s = play(s, index("deprive", s), [100, 101]);
    expect(s.player.barrier).toBe(10);
    expect(s.boss.hp).toBe(28);
  });
  it("盾打は使用前バリアを参照し、迎撃上限は強化しない", () => {
    let s = setup("護");
    s.player.mana = tokens(["blue", "red", "blue"]);
    s.player.amp = true;
    s = play(s, index("intercept", s), [100, 101]);
    expect(s.player.barrier).toBe(10);
    expect(s.player.counter).toBe(8);
    s.player.barrier = 6;
    s.player.amp = true;
    s.player.mana[0].tuned = true;
    s = play(s, index("shieldStrike", s), [102]);
    expect(s.boss.hp).toBe(25);
    expect(s.player.barrier).toBe(6);
  });
  it("重複ID・不存在ID・使用済み・キャンセル相当の未確定入力は不変", () => {
    const s = setup("技");
    s.player.mana = tokens(["yellow", "yellow"]);
    const before = structuredClone(s);
    expect(play(s, index("branch", s), [100, 100])).toBe(s);
    expect(play(s, index("branch", s), [100, 999])).toBe(s);
    expect(play(s, index("tune", s), [100])).toBe(s);
    expect(s).toEqual(before);
    const n = play(s, index("branch", s), [100, 101]);
    expect(play(n, index("branch", n), [100, 101])).toBe(n);
  });
});
describe("M2連戦・名前・初期化", () => {
  it("3戦で同一人物を王に継承し、次英雄を勝利時だけ一度抽選する", () => {
    let run = newRun(123);
    for (let win = 0; win < 3; win++) {
      const style = (Object.keys(STYLES) as Style[]).find(
        (s) => !run.usedStyles.includes(s),
      )!;
      run = chooseStyle(previewStyle(run, style), style);
      const name = run.champion!.name;
      run = settleRun(run, "player");
      expect(settleRun(run, "player")).toBe(run);
      if (win < 2) {
        const hero = run.hero;
        run = nextHero(run);
        expect(run.king.name).toBe(name);
        expect(run.hero).toBe(hero);
        expect(chooseStyle(run, style)).toBe(run);
        const b = createBattle(1, {
          boss: run.king,
          player: {
            name: hero,
            deck: styleDeck(style === "技" ? "力" : "技"),
            initialBag: bag,
          },
        });
        expect(b.boss.hp).toBe(40);
        expect(b.boss.pool).toHaveLength(0);
        expect(b.boss.barrier).toBe(0);
      }
    }
    expect(run.wins).toBe(3);
    expect(run.phase).toBe("end");
    expect(new Set(run.used).size).toBe(4);
    expect(newRun(123).used).toEqual(["バドラー", "アヴァン"]);
  });
  it.each(["boss", "draw"] as const)("%sでは次英雄を生成しない", (result) => {
    const r = chooseStyle(previewStyle(newRun(4), "力"), "力"),
      n = settleRun(r, result);
    expect(n.phase).toBe("end");
    expect(n.used).toEqual(r.used);
    expect(n.seed).toBe(r.seed);
  });
});
it("M2の実デッキ・返却前支払い・効果をv1ログに記録し旧検証を通す", () => {
  let record: BattleRecord | undefined,
    id = 0;
  const s = setup();
  s.player.mana = tokens(["yellow", "red", "red"]);
  const c = new BattleController(s, 7, {
    id: () => `m2-${++id}`,
    now: () => 100000,
    save: (r) => {
      record = structuredClone(r);
    },
    sessionId: "test",
    buildId: "test",
    notify() {},
  });
  c.dispatch({
    type: "play-card",
    cardIndex: index("ignite", s),
    selectedMana: [100],
  });
  c.dispatch({
    type: "play-card",
    cardIndex: index("heavy", s),
    selectedMana: [101, 102],
    options: { returnId: 101 },
  });
  expect(validateRecord(record)).toEqual([]);
  const e = record!.events.at(-1)!;
  if (e.event_type !== "card_played") throw Error("event");
  expect(e.payload.consumed).toHaveLength(2);
  expect(e.payload.effects!.returned[0].id).toBe(101);
  const first = record!.events[0];
  if (first.event_type === "battle_started")
    expect(first.payload.decks!.boss[1].damage).toBe(12);
});
it("3流派のAIは上限内で合法・再現可能であり、未来の抽選seedで初手を変えない", () => {
  let max = 0;
  for (const style of Object.keys(STYLES) as Style[])
    for (let seed = 1; seed <= 12; seed++) {
      const s = setup(style);
      s.boss.deck = styleDeck(style);
      s.turn = "boss";
      s.phase = "acting";
      s.boss.mana = tokens(["red", "blue", "yellow", "yellow", "blue"]);
      s.seed = seed;
      const r = searchBossAction(s);
      max = Math.max(max, r.transitions);
      expect(r.transitions).toBeLessThanOrEqual(
        AI_SEARCH_LIMITS.maxTransitions,
      );
      expect(searchBossAction(structuredClone(s))).toEqual(r);
      if (r.action) {
        expect([...legalCardActions(s)]).toContainEqual(r.action);
        expect(bossStep(s)).toEqual(
          play(s, r.action.cardIndex, r.action.manaIds, r.action.options),
        );
      }
      const other = structuredClone(s);
      other.seed = 99999;
      expect(searchBossAction(other).action).toEqual(r.action);
    }
  console.log("M2 AI max transitions", max);
});
it("各流派の固定seed戦闘が合法操作で決着まで進む", () => {
  for (const style of Object.keys(STYLES) as Style[]) {
    let s = setup(style);
    for (let i = 0; i < 500 && !s.result; i++) {
      if (s.turn === "boss") s = bossStep(s);
      else {
        const a = legalCardActions(s).next().value;
        s = a ? play(s, a.cardIndex, a.manaIds, a.options) : endTurn(s, []);
      }
      if (s.phase === "drawing") s = finishDrawing(s);
    }
    expect(s.result).toBeTruthy();
  }
  expect(M2_CARDS).toHaveLength(10);
});

it("M2増幅待機は相手ターン中保持し、次の自ターン開始で失効する", () => {
  let s = setup();
  s.player.mana = tokens(["yellow", "yellow"]);
  s = play(s, index("amplify", s), [100, 101]);
  s = endTurn(s, []);
  expect(s.player.amp).toBe(true);
  s = finishDrawing(s);
  s = endTurn(s, []);
  expect(s.player.amp).toBe(false);
});
it("継承袋の初期構成で通常・追加抽選を補充し、ボス追加マナも全て表示する", () => {
  const s = setup("技");
  s.turn = "boss";
  s.boss.deck = styleDeck("技");
  s.boss.initialBag = ["red"];
  s.boss.mana = tokens(["yellow", "yellow", "blue", "red", "red"]);
  s.boss.bag = [];
  const n = play(s, index("branch", s), [100, 101]);
  expect(n.lastAction!.drawn[0].color).toBe("red");
  expect(n.boss.mana).toHaveLength(4);
});
