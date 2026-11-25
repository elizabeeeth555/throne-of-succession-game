import { expect, it } from "vitest";
import { BUILDING_CARDS } from "./buildingRules";
import { createBattle, play, endTurn, finishDrawing, deckOf } from "./engine";
import { searchBossAction, bossStep, AI_SEARCH_LIMITS } from "./bossAI";
import { legalCardActions } from "./legalActions";
import { newRun, chooseStyle, previewStyle, nextHero, settleRun } from "../run";
import { skipExchange, exchangeCard } from "../deckbuilding";
import type { Color, ManaColor } from "./types";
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
it.each(Array.from({ length: 20 }, (_, i) => i))(
  "構築デッキ構成%dと白支払いで探索が上限内に終了し、合法な初手を実行する",
  (offset) => {
    const deck = Array.from(
      { length: 5 },
      (_, i) => BUILDING_CARDS[(i + offset) % 20],
    );
    let s = createBattle(14, {
      boss: { deck, initialBag: bag, name: "王", building: true },
    });
    s = finishDrawing(endTurn(s, []));
    s.boss.mana = (
      ["red", "blue", "yellow", "white", "yellow"] as ManaColor[]
    ).map((color, i) => ({ id: 100 + i, color, old: i < 2 }));
    s.boss.barrier = 8;
    s.boss.counter = 8;
    s.boss.counterIgnoresBarrier = true;
    const before = structuredClone(s),
      r = searchBossAction(s);
    expect(r.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
    expect(searchBossAction(structuredClone(s))).toEqual(r);
    expect(s).toEqual(before);
    if (r.action) {
      expect([...legalCardActions(s)]).toContainEqual(r.action);
      expect(
        play(s, r.action.cardIndex, r.action.manaIds, r.action.options),
      ).not.toBe(s);
    }
    expect(bossStep(s)).not.toBe(s);
    const other = { ...s, seed: 99999 };
    const b = searchBossAction(other);
    expect(b.action?.cardIndex).toBe(r.action?.cardIndex);
    expect(b.action?.manaIds).toEqual(r.action?.manaIds);
  },
);
it("交換デッキの3戦が固定シード・合法操作で完了し、計測を伴わない内部探索も乱数を消費しない", () => {
  let run = newRun(76, true);
  for (const style of ["護", "力", "技"] as const) {
    run = chooseStyle(previewStyle(run, style), style);
    run = exchangeCard(run, run.offered![0], run.champion!.deck[0].id);
    run = skipExchange(run);
    let s = createBattle(83, { player: run.champion!, boss: run.king });
    for (let step = 0; step < 800 && !s.result; step++) {
      if (s.turn === "boss") s = bossStep(s);
      else {
        const a = legalCardActions(s).next().value;
        s = a ? play(s, a.cardIndex, a.manaIds, a.options) : endTurn(s, []);
      }
      if (s.phase === "drawing") s = finishDrawing(s);
    }
    expect(s.result).not.toBeNull();
    // 継承自体の各経路を戦闘勝敗と独立に検証する。
    run = settleRun(run, "player");
    if (run.wins < 3) {
      const deck = run.champion!.deck;
      run = nextHero(run);
      expect(run.king.deck).toEqual(deck);
    }
  }
  expect(run.wins).toBe(3);
});
it("初代王は構築英雄と同居しても従来の増幅＋6・重撃12を使う", () => {
  const run = skipExchange(
    skipExchange(chooseStyle(previewStyle(newRun(3, true), "力"), "力")),
  );
  let s = createBattle(4, { player: run.champion!, boss: run.king });
  s = finishDrawing(endTurn(s, []));
  s.boss.mana = (["yellow", "yellow", "red", "red"] as Color[]).map(
    (color, i) => ({ id: 100 + i, color, old: false }),
  );
  const amp = deckOf(s).findIndex((c) => c.id === "amplify"),
    heavy = deckOf(s).findIndex((c) => c.id === "heavy");
  s = play(s, amp, [100, 101]);
  s = play(s, heavy, [102, 103]);
  expect(s.player.hp).toBe(22);
});
