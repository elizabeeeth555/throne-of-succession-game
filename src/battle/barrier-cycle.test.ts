import { describe, expect, it } from "vitest";
import {
  canPlay,
  createBattle,
  deckOf,
  endTurn,
  finishDrawing,
  play,
} from "./engine";
import { CARDS, M2_CARDS, styleDeck } from "./rules";
import { bossStep, searchBossAction, AI_SEARCH_LIMITS } from "./bossAI";
import { chooseStyle, newRun, nextHero, previewStyle, settleRun } from "../run";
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
function setup(side: Side = "player") {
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
  let s = createBattle(7, {
    player: { name: "英雄", deck: styleDeck("護"), initialBag: bag },
    boss: { name: "王", deck: styleDeck("護"), initialBag: bag },
  });
  if (side === "boss") s = finishDrawing(endTurn(s, []));
  return s;
}
const use = (s: Battle, id: string) => play(s, index(s, id));
const pass = (s: Battle) => finishDrawing(endTurn(s, []));
const cycle = (s: Battle) => pass(pass(s));

it("新しい護5枚と11種のカードを採用し、力・技・初代王を維持する", () => {
  expect(styleDeck("護").map((c) => c.id)).toEqual([
    "slash",
    "guard",
    "intercept",
    "barrierRelease",
    "barrierExtension",
  ]);
  expect(styleDeck("力").map((c) => c.id)).toEqual([
    "slash",
    "guard",
    "heavy",
    "ignite",
    "amplify",
  ]);
  expect(styleDeck("技").map((c) => c.id)).toEqual([
    "slash",
    "guard",
    "tune",
    "deprive",
    "branch",
  ]);
  expect(M2_CARDS).toHaveLength(11);
  expect(M2_CARDS.some((c) => c.id === "shieldStrike")).toBe(false);
  expect(newRun(7).king.deck).toEqual(CARDS);
});

describe.each(["player", "boss"] as Side[])("%sのバリア蓄積・解放", (side) => {
  it.each([false, true])(
    "展延は他カードのバリアも合算し、相手攻撃後の残量を1回だけ持ち越す guardFirst=%s",
    (guardFirst) => {
      let s = mana(setup(side), ["blue", "yellow"]);
      const before = structuredClone(s);
      s = use(s, guardFirst ? "guard" : "barrierExtension");
      s = use(s, guardFirst ? "barrierExtension" : "guard");
      expect(s[side]).toMatchObject({ barrier: 10, barrierCarry: true });
      expect(s.seed).toBe(before.seed);
      expect(s[side].bag).toEqual(before[side].bag);
      expect(s[side].drawn).toEqual(before[side].drawn);
      s = mana(pass(s), ["red"]);
      s = use(s, "slash");
      expect(s[side]).toMatchObject({ hp: 40, barrier: 4, barrierCarry: true });
      s = pass(s);
      expect(s.turn).toBe(side);
      expect(s[side]).toMatchObject({
        barrier: 4,
        barrierCarry: false,
        used: [],
      });
      expect(s.log.some((m) => m.includes("バリア4を持ち越し"))).toBe(true);
      s = cycle(s);
      expect(s[side]).toMatchObject({ barrier: 0, barrierCarry: false });
    },
  );
  it("再使用で毎自ターン4ずつ蓄積でき、再使用しなければ次の自ターンに失効する", () => {
    let s = setup(side);
    for (let turn = 1; turn <= 6; turn++) {
      s = use(mana(s, ["yellow"]), "barrierExtension");
      expect(s[side].barrier).toBe(4 * turn);
      expect(use(s, "barrierExtension")).toBe(s);
      s = cycle(s);
      expect(s[side]).toMatchObject({
        barrier: 4 * turn,
        barrierCarry: false,
        counter: 0,
      });
    }
    s = cycle(s);
    expect(s[side].barrier).toBe(0);
  });
  it("全吸収で0になった場合も展延権を消費し、次のターンへ権利だけを残さない", () => {
    let s = use(mana(setup(side), ["yellow"]), "barrierExtension");
    s = use(mana(pass(s), ["red"]), "slash");
    expect(s[side]).toMatchObject({ barrier: 0, hp: 38 });
    s = pass(s);
    expect(s[side]).toMatchObject({ barrier: 0, barrierCarry: false });
    s = use(mana(s, ["blue"]), "guard");
    expect(s[side].barrier).toBe(6);
    expect(cycle(s)[side].barrier).toBe(0);
  });
  it("展延はバリアだけを残し、迎撃残量・貫通属性・使用済み状態は通常どおりリセットする", () => {
    let s = mana(setup(side), ["blue", "blue", "yellow"]);
    s = use(use(s, "intercept"), "barrierExtension");
    s = use(mana(pass(s), ["red"]), "slash");
    expect(s[side]).toMatchObject({
      barrier: 4,
      counter: 2,
      counterIgnoresBarrier: true,
    });
    expect(s[foe(side)].hp).toBe(34);
    s = pass(s);
    expect(s[side]).toMatchObject({
      barrier: 4,
      counter: 0,
      counterIgnoresBarrier: false,
      barrierCarry: false,
      used: [],
    });
    s = use(mana(pass(s), ["red"]), "slash");
    expect(s[side].hp).toBe(38);
    expect(s[foe(side)].hp).toBe(34); // 残ったバリアが吸収しても、迎撃待機はもうない。
  });
  it.each([0, 7, 1000])(
    "護壁解放はバリア%dを全消費し、固定加算・上限なしで通常バリア軽減を適用する",
    (barrier) => {
      const s = mana(setup(side), ["red", "red"]);
      s[side].barrier = barrier;
      s[foe(side)].barrier = 5;
      const before = structuredClone(s);
      const n = use(s, "barrierRelease");
      expect(s).toEqual(before);
      expect(n[side]).toMatchObject({ barrier: 0, mana: [] });
      expect(n[foe(side)].barrier).toBe(Math.max(0, 5 - barrier));
      expect(n[foe(side)].hp).toBe(Math.max(0, 40 - Math.max(0, barrier - 5)));
      expect(
        n.log.some((m) =>
          m.includes(`バリア${barrier}を全消費、基礎ダメージ${barrier}`),
        ),
      ).toBe(true);
      expect(n.seed).toBe(before.seed);
      expect(n[side].bag).toEqual(before[side].bag);
      expect(use(n, "barrierRelease")).toBe(n);
    },
  );
  it.each([
    { color: "red" as Color, label: "赤＋赤" },
    { color: "blue" as Color, label: "赤＋青" },
    { color: "yellow" as Color, label: "赤＋黄" },
  ])("護壁解放は$labelの実マナ2個で全消費できる", ({ color }) => {
    const s = mana(setup(side), ["red", color]);
    s[side].barrier = 11;
    const before = structuredClone(s);
    const ids = [...s[side].mana].reverse().map((m) => m.id);
    expect(canPlay(s, index(s, "barrierRelease"))).toBe(true);
    const n = play(s, index(s, "barrierRelease"), ids);
    expect(n).not.toBe(s);
    expect(s).toEqual(before);
    expect(n[side].barrier).toBe(0);
    expect(n[foe(side)].hp).toBe(29);
    expect(n.lastAction!.paid.map((m) => m.color)).toEqual([color, "red"]);
    expect(n[side].mana).toHaveLength(0);
  });
  it("護壁解放は赤なし・1個・同一物理IDの重複を拒否し、持越マナを任意枠に使える", () => {
    let s = mana(setup(side), ["blue", "yellow"]);
    expect(canPlay(s, index(s, "barrierRelease"))).toBe(false);
    expect(play(s, index(s, "barrierRelease"))).toBe(s);
    s = mana(setup(side), ["red"]);
    expect(canPlay(s, index(s, "barrierRelease"))).toBe(false);
    s = mana(setup(side), ["red", "blue"]);
    s[side].barrier = 9;
    s[side].mana[1].old = true;
    const ids = s[side].mana.map((m) => m.id);
    expect(play(s, index(s, "barrierRelease"), [ids[0], ids[0]])).toBe(s);
    const n = play(s, index(s, "barrierRelease"), ids);
    expect(n.lastAction!.paid.map((m) => m.old)).toEqual([false, true]);
    expect(n[foe(side)].hp).toBe(31);
    expect(n[side].barrier).toBe(0);
  });
  it("護壁解放の後も迎撃待機は残り、後から防御を使えばその吸収分で反撃できる", () => {
    let s = mana(setup(side), ["blue", "yellow", "red", "red", "blue"]);
    s = use(use(s, "intercept"), "barrierRelease");
    expect(s[side]).toMatchObject({ barrier: 0, counter: 8 });
    expect(s[foe(side)].hp).toBe(34);
    s = use(s, "guard");
    s = use(mana(pass(s), ["red"]), "slash");
    expect(s[side]).toMatchObject({ hp: 40, barrier: 0, counter: 2 });
    expect(s[foe(side)].hp).toBe(28);
  });
  it("護壁解放と迎撃の順序を反映し、敵迎撃への攻撃時に消費した自バリアが復活しない", () => {
    let s = mana(setup(side), ["red", "red", "blue", "yellow"]);
    s[side].barrier = 12;
    s[foe(side)].barrier = 6;
    s[foe(side)].counter = 8;
    s[foe(side)].counterIgnoresBarrier = true;
    s = use(s, "barrierRelease");
    expect(s[side]).toMatchObject({ hp: 34, barrier: 0, counter: 0 });
    expect(s[foe(side)]).toMatchObject({ hp: 34, barrier: 0, counter: 2 });
    s = use(s, "intercept");
    expect(s[side]).toMatchObject({ barrier: 6, counter: 8 });
  });
  it("展延後に全消費して0なら持ち越さず、展延を解放の後に使えば4を持ち越す", () => {
    const s = mana(setup(side), ["red", "red", "yellow"]);
    s[side].barrier = 10;
    const releasedLast = use(use(s, "barrierExtension"), "barrierRelease");
    expect(releasedLast[foe(side)].hp).toBe(26);
    expect(cycle(releasedLast)[side]).toMatchObject({
      barrier: 0,
      barrierCarry: false,
    });
    const extendedLast = use(use(s, "barrierRelease"), "barrierExtension");
    expect(extendedLast[foe(side)].hp).toBe(30);
    expect(cycle(extendedLast)[side]).toMatchObject({
      barrier: 4,
      barrierCarry: false,
    });
  });
});

it("新カードは支払い・フェーズ・1自ターン1回を検証し、不正操作では袋・乱数・権利を変えない", () => {
  const s = mana(setup(), ["red", "red", "yellow"]),
    before = structuredClone(s);
  const release = index(s, "barrierRelease"),
    extension = index(s, "barrierExtension");
  for (const ids of [[], [100], [100, 100], [100, 999], [102, 999]])
    expect(play(s, release, ids)).toBe(s);
  expect(play(s, extension, [100])).toBe(s);
  expect(play(s, extension, [999])).toBe(s);
  expect(play(s, extension, [102], { targetId: 100 })).toBe(s);
  expect(play(s, extension, [102], { color: "red" })).toBe(s);
  expect(s).toEqual(before);
  expect(canPlay({ ...s, phase: "drawing" }, release)).toBe(false);
  const n = play(s, extension, [102]);
  expect(play(n, extension, [102])).toBe(n);
});

it("ボスは0バリアの解放を浪費せず、合法な順序で勝利を選ぶ", () => {
  let s = mana(setup("boss"), ["red", "red"]);
  s.boss.used = [index(s, "slash")];
  expect(searchBossAction(s).action).toBeUndefined();
  expect(bossStep(s).turn).toBe("player");
  s = mana(setup("boss"), ["yellow", "red", "red"]);
  s.boss.barrier = 6;
  s.player.hp = 10;
  const before = structuredClone(s);
  const r = searchBossAction(s);
  expect(r.action).toBeDefined();
  expect(r.score).toBe(Infinity);
  expect(s).toEqual(before);
  let n = s;
  for (let i = 0; i < 3 && !n.result && n.turn === "boss"; i++)
    n = bossStep(n);
  expect(n.result).toBe("boss");
  // 同じマナで「展延→赤2の解放」も有効。AIは別の勝利手順を選んでもよい。
  const expanded = play(s, index(s, "barrierExtension"), [200]);
  expect(expanded.boss).toMatchObject({ barrier: 10, barrierCarry: true });
  expect(play(expanded, index(expanded, "barrierRelease"), [201, 202]).result).toBe("boss");
});

it("継承した護ボスが新しい5枚を使い、現在ターンで作ったバリアを次ターンへ残す", () => {
  let run = chooseStyle(previewStyle(newRun(123), "護"), "護", "specialized");
  run = nextHero(settleRun(run, "player"));
  run = chooseStyle(previewStyle(run, "力"), "力");
  let s = createBattle(7, { boss: run.king, player: run.champion! });
  expect(deckOf(s, "boss").map((c) => c.id)).toEqual(
    styleDeck("護").map((c) => c.id),
  );
  s = mana(pass(s), ["blue", "yellow"]);
  for (let i = 0; i < 8 && s.turn === "boss"; i++) s = bossStep(s);
  expect(s.turn).toBe("player");
  expect(s.boss).toMatchObject({ barrier: 10, barrierCarry: true });
  s = pass(s);
  expect(s.boss).toMatchObject({
    barrier: 10,
    barrierCarry: false,
    counter: 0,
  });
});

it("護AIは5マナの全色構成と持越権の有無で合法・再現可能に探索を終了する", () => {
  for (let red = 0; red <= 5; red++)
    for (let blue = 0; blue <= 5 - red; blue++)
      for (const carry of [false, true]) {
        const s = mana(setup("boss"), [
          ...Array<Color>(red).fill("red"),
          ...Array<Color>(blue).fill("blue"),
          ...Array<Color>(5 - red - blue).fill("yellow"),
        ]);
        s.boss.barrier = 10;
        s.boss.barrierCarry = carry;
        const r = searchBossAction(s);
        expect(r.transitions).toBeLessThanOrEqual(
          AI_SEARCH_LIMITS.maxTransitions,
        );
        expect(searchBossAction({ ...s, seed: 99999 }).action).toEqual(
          r.action,
        );
        if (r.action)
          expect(
            play(s, r.action.cardIndex, r.action.manaIds, r.action.options),
          ).not.toBe(s);
      }
});

it.each(["player", "boss"] as Side[])(
  "%sのログに獲得・吸収・持ち越し・全消費の実値を既存形式で記録する",
  (side) => {
    let record: BattleRecord | undefined,
      id = 0;
    const s = mana(setup(side), ["yellow", "blue"]);
    const c = new BattleController(s, 7, {
      id: () => `barrier-${++id}`,
      now: () => 100000,
      sessionId: "test",
      buildId: "test",
      save: (r) => {
        record = structuredClone(r);
      },
      notify() {},
    });
    const dispatch = (id: string) =>
      c.dispatch({ type: "play-card", cardIndex: index(c.state, id) });
    const passTurn = () => {
      c.dispatch({ type: "end-turn", manaIds: [] });
      if (c.state.phase === "drawing") c.dispatch({ type: "boss-step" });
    };
    dispatch("barrierExtension");
    dispatch("guard");
    passTurn();
    mana(c.state, ["red"]);
    dispatch("slash");
    passTurn();
    const started = record!.events
      .filter((e) => e.event_type === "turn_started" && e.payload.side === side)
      .at(-1)!;
    if (started.event_type !== "turn_started")
      throw Error("turn event missing");
    expect(started.payload.actor_state).toMatchObject({
      barrier: 4,
      counter: 0,
    });
    mana(c.state, ["red", "red"]);
    dispatch("barrierRelease");
    const released = record!.events.at(-1)!;
    if (released.event_type !== "card_played")
      throw Error("card event missing");
    expect(released.payload.changes[side].before.barrier).toBe(4);
    expect(released.payload.changes[side].after.barrier).toBe(0);
    expect(released.payload.changes[foe(side)].after.hp).toBe(36);
    expect(released.payload.consumed.map((m) => m.color)).toEqual([
      "red",
      "red",
    ]);
    expect(validateRecord(JSON.parse(JSON.stringify(record)))).toEqual([]);
  },
);

it("旧護デッキの盾打・増幅を含む保存済みv1カード定義もJSONとして読み取れる", () => {
  let record: BattleRecord | undefined,
    id = 0;
  new BattleController(setup(), 7, {
    id: () => `legacy-${++id}`,
    now: () => 100000,
    sessionId: "legacy",
    buildId: "legacy",
    save: (r) => {
      record = structuredClone(r);
    },
    notify() {},
  });
  const started = record!.events[0];
  if (started.event_type !== "battle_started")
    throw Error("start event missing");
  const oldDeck = [
    CARDS[0],
    CARDS[2],
    M2_CARDS.find((c) => c.id === "intercept")!,
    {
      id: "shieldStrike",
      name: "盾打",
      cost: ["red"] as const,
      damage: 4,
      barrier: 0,
      counter: 0,
      icon: "⚒",
      description:
        "4＋使用直前のバリアの半分（切捨て）のダメージ。バリアは消費しない。",
    },
    CARDS[3],
  ];
  // 旧記録のカード効果を現行ルールへ置換せず、保存されたスナップショットを維持する。
  started.payload.cards = oldDeck;
  started.payload.decks!.player = oldDeck;
  const json = JSON.stringify(record),
    loaded = JSON.parse(json);
  expect(validateRecord(loaded)).toEqual([]);
  expect(JSON.stringify(loaded)).toBe(json);
});
