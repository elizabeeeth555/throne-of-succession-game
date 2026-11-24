import { describe, expect, it } from "vitest";
import {
  canPlay,
  createBattle,
  deckOf,
  endTurn,
  finishDrawing,
  play,
} from "./engine";
import { CARDS, M2_CARDS } from "./rules";
import { legalCardActions } from "./legalActions";
import { searchBossAction, bossStep } from "./bossAI";
import { BattleController } from "../telemetry/recorder";
import { validateRecord } from "../telemetry/validation";
import type { BattleRecord } from "../telemetry/events";
import type { Battle, Color, Side } from "./types";

// 効果は実カードのまま、試験デッキ内で別カードとして識別できるIDだけを付ける。
const mixedDeck = [
  CARDS[0],
  { ...CARDS.find((c) => c.id === "intercept")!, id: "normal-intercept" },
  { ...M2_CARDS.find((c) => c.id === "intercept")!, id: "piercing-intercept" },
  CARDS[1],
  CARDS[2],
];
const opponent = (side: Side): Side => (side === "player" ? "boss" : "player");
const cardIndex = (s: Battle, id: string) =>
  deckOf(s).findIndex((c) => c.id === id);
const counterIndex = (piercing: boolean) => (piercing ? 2 : 1);
function mana(s: Battle, colors: Color[]) {
  s[s.turn].mana = colors.map((color, i) => ({
    id: (s.turn === "player" ? 100 : 200) + i,
    color,
    old: false,
  }));
  return s;
}
function setup(side: Side) {
  let s = createBattle(7, {
    player: {
      deck: mixedDeck,
      name: "英雄",
      initialBag: ["red", "blue", "yellow"],
    },
    boss: {
      deck: mixedDeck,
      name: "王",
      initialBag: ["red", "blue", "yellow"],
    },
  });
  if (side === "boss") s = finishDrawing(endTurn(s, []));
  return mana(s, ["blue", "blue", "blue", "blue"]);
}
function activate(s: Battle, piercing: boolean) {
  return play(s, counterIndex(piercing));
}
function attack(s: Battle) {
  const n = mana(finishDrawing(endTurn(s, [])), ["red"]);
  n[n.turn].barrier = 10;
  return play(n, cardIndex(n, "slash"));
}

describe.each(["player", "boss"] as Side[])(
  "%sの混在デッキの反撃状態",
  (side) => {
    it.each([false, true])(
      "使用した迎撃だけで反撃属性が決まり、未使用カードは影響しない piercing=%s",
      (piercing) => {
        const s = setup(side),
          before = structuredClone(s);
        const activated = activate(s, piercing);
        expect(s).toEqual(before);
        expect(activated[side]).toMatchObject({
          counter: 8,
          counterIgnoresBarrier: piercing,
        });
        expect(activated[side].used).toEqual([counterIndex(piercing)]);
        const hit = attack(activated);
        expect(hit[opponent(side)]).toMatchObject({
          hp: piercing ? 34 : 40,
          barrier: piercing ? 10 : 4,
        });
        expect(hit[side]).toMatchObject({
          hp: 40,
          counter: 2,
          counterIgnoresBarrier: piercing,
        });
        expect(hit.log).toContain("吸収 6 / 反撃 6");
      },
    );
    it("次の自ターンで貫通属性も失効し、その後の通常迎撃に持ち越さない", () => {
      let s = activate(setup(side), true);
      s = finishDrawing(endTurn(s, []));
      expect(s[side].counterIgnoresBarrier).toBe(true);
      s = finishDrawing(endTurn(s, []));
      expect(s[side]).toMatchObject({
        counter: 0,
        counterIgnoresBarrier: false,
        barrier: 0,
      });
      s = activate(mana(s, ["blue", "blue"]), false);
      const hit = attack(s);
      expect(hit[opponent(side)]).toMatchObject({ hp: 40, barrier: 4 });
    });
    it.each([false, true])(
      "異種の同時待機は属性を上書きせず、カード・支払い・乱数も不変 piercingFirst=%s",
      (piercing) => {
        let s = activate(setup(side), piercing);
        const other = counterIndex(!piercing),
          before = structuredClone(s);
        expect(canPlay(s, other)).toBe(false);
        expect(
          [...legalCardActions(s)].some((a) => a.cardIndex === other),
        ).toBe(false);
        expect(play(s, other)).toBe(s);
        expect(s).toEqual(before);
        // 次の自ターンなら、前の待機は消えているため他方も使用できる。
        s = finishDrawing(endTurn(finishDrawing(endTurn(s, [])), []));
        s = activate(mana(s, ["blue", "blue"]), !piercing);
        expect(s[side]).toMatchObject({
          counter: 8,
          counterIgnoresBarrier: !piercing,
        });
      },
    );
    it("吸収0では属性も残量も消費せず、累計8を使い切ると待機属性も解除する", () => {
      let s = activate(setup(side), true);
      s = play(s, cardIndex(s, "guard"));
      s = mana(finishDrawing(endTurn(s, [])), ["red", "red", "red"]);
      s[s.turn].barrier = 10;
      s[s.turn].counter = 8;
      const noBarrier = structuredClone(s);
      noBarrier[side].barrier = 0;
      const noCounter = play(noBarrier, cardIndex(noBarrier, "slash"));
      expect(noCounter[side]).toMatchObject({
        counter: 8,
        counterIgnoresBarrier: true,
      });
      expect(noCounter[opponent(side)]).toMatchObject({
        hp: 40,
        barrier: 10,
        counter: 8,
      });
      s = play(s, cardIndex(s, "slash"));
      s = play(s, cardIndex(s, "heavy"));
      expect(s[side]).toMatchObject({
        counter: 0,
        counterIgnoresBarrier: false,
      });
      expect(s[opponent(side)]).toMatchObject({
        hp: 32,
        barrier: 10,
        counter: 8,
      });
    });
  },
);

it("属性を持たない従来のcounter状態はデッキに関係なく通常反撃として扱う", () => {
  const s = setup("player");
  s.player.counter = 8;
  s.player.barrier = 6;
  delete s.player.counterIgnoresBarrier;
  const hit = attack(s);
  expect(hit.boss).toMatchObject({ hp: 40, barrier: 4 });
});

it("ボスAIも反撃の発動状態で危険性を評価し、同じcounterでも属性の違いを混同しない", () => {
  let base = activate(setup("player"), true);
  base = mana(finishDrawing(endTurn(base, [])), ["red"]);
  base.boss.hp = 5;
  base.boss.barrier = 100;
  base.boss.used = deckOf(base)
    .map((_, i) => i)
    .filter((i) => i !== cardIndex(base, "slash"));
  const normal = structuredClone(base);
  normal.player.counterIgnoresBarrier = false;
  expect(searchBossAction(base).action).toBeUndefined();
  expect(bossStep(base).result).toBeNull();
  expect(searchBossAction(normal).action?.cardIndex).toBe(
    cardIndex(normal, "slash"),
  );
  expect(bossStep(normal).boss.hp).toBe(5);
});

it.each([false, true])(
  "混在デッキでもcounterの既存ログ形式と実際のHP・バリア変化を保つ piercing=%s",
  (piercing) => {
    const s = setup("player");
    let record: BattleRecord | undefined,
      id = 0;
    const controller = new BattleController(s, 7, {
      id: () => `counter-${++id}`,
      now: () => 100000,
      sessionId: "test",
      buildId: "test",
      save: (r) => {
        record = structuredClone(r);
      },
      notify() {},
    });
    controller.dispatch({
      type: "play-card",
      cardIndex: counterIndex(piercing),
    });
    const activated = record!.events.at(-1)!;
    if (activated.event_type !== "card_played")
      throw Error("card event missing");
    expect(activated.payload.changes.player.after.counter).toBe(8);
    expect(activated.payload.card_id).toBe(
      piercing ? "piercing-intercept" : "normal-intercept",
    );
    controller.dispatch({ type: "end-turn", manaIds: [] });
    controller.dispatch({ type: "boss-step" });
    mana(controller.state, ["red"]);
    controller.state.boss.barrier = 10;
    controller.dispatch({
      type: "play-card",
      cardIndex: cardIndex(controller.state, "slash"),
    });
    expect(validateRecord(JSON.parse(JSON.stringify(record)))).toEqual([]);
    const hit = record!.events.at(-1)!;
    if (hit.event_type !== "card_played") throw Error("card event missing");
    expect(hit.payload.changes.player.after.counter).toBe(2);
    expect(hit.payload.changes.boss.after).toMatchObject({
      hp: piercing ? 34 : 40,
      barrier: piercing ? 10 : 4,
    });
  },
);
