import { describe, expect, it } from "vitest";
import { BUILDING_CARDS, CARD_STYLES } from "./battle/buildingRules";
import { STYLES, styleDeck, type Style } from "./battle/rules";
import { exchangeCard, skipExchange } from "./deckbuilding";
import { newRun, previewStyle, chooseStyle, settleRun, nextHero } from "./run";

const start = (seed: number, style: Style) =>
  chooseStyle(previewStyle(newRun(seed, true), style), style);
it("構築の20枚は一意で、固定試遊のカード定義を変更しない", () => {
  expect(BUILDING_CARDS).toHaveLength(20);
  expect(new Set(BUILDING_CARDS.map((c) => c.id)).size).toBe(20);
  expect(
    newRun(1, true).king.deck.find((c) => c.id === "amplify")!.ampMultiplier,
  ).toBeUndefined();
  expect(start(1, "護").champion!.deck.map((c) => c.id)).toEqual([
    "slash", "guard", "intercept", "shieldStrike", "barrierExtension",
  ]);
  expect(styleDeck("護").map((c) => c.id)).toEqual([
    "slash", "guard", "intercept", "barrierRelease", "barrierExtension",
  ]);
  for (const style of ["力", "技"] as const) {
    expect(start(1, style).champion!.deck.map((c) => c.id)).toEqual(STYLES[style]);
  }
});
it("護壁解放は護の交換候補に残り、見送り後の新初期5枚を次の王へ継承する", () => {
  expect(CARD_STYLES.護).toContain("barrierRelease");
  expect(Array.from({ length: 60 }, (_, i) => start(i + 1, "護"))
    .some((run) => run.offered!.includes("barrierRelease"))).toBe(true);
  let run = start(51, "護");
  const deck = run.champion!.deck;
  run = nextHero(settleRun(skipExchange(skipExchange(run)), "player"));
  expect(run.king.deck).toEqual(deck);
  expect(run.king.deck.some((c) => c.id === "shieldStrike")).toBe(true);
  expect(run.king.deck.some((c) => c.id === "barrierRelease")).toBe(false);
});
describe.each(Object.keys(STYLES) as Style[])("%sの構築", (style) => {
  it("60シードで未所持3候補・所属候補保証・重複なし・2機会を満たす", () => {
    for (let seed = 1; seed <= 60; seed++) {
      let run = start(seed, style);
      expect(start(seed, style)).toEqual(run);
      for (let chance = 2; chance > 0; chance--) {
        expect(run.phase).toBe("exchange");
        expect(run.exchangesLeft).toBe(chance);
        expect(run.offered).toHaveLength(3);
        expect(new Set(run.offered).size).toBe(3);
        expect(
          run.offered!.every(
            (id) => !run.champion!.deck.some((c) => c.id === id),
          ),
        ).toBe(true);
        expect(run.offered!.some((id) => CARD_STYLES[style].includes(id))).toBe(
          true,
        );
        run = exchangeCard(run, run.offered![0], run.champion!.deck[0].id);
        expect(new Set(run.champion!.deck.map((c) => c.id)).size).toBe(5);
      }
      expect(run.phase).toBe("battle");
    }
  });
  it("見送りは機会だけを消費し、不正な選択・画面での未確定選択は乱数もデッキも不変", () => {
    const run = start(21, style),
      before = structuredClone(run);
    expect(exchangeCard(run, "invalid", run.champion!.deck[0].id)).toBe(run);
    expect(exchangeCard(run, run.offered![0], "invalid")).toBe(run);
    expect(
      exchangeCard(run, run.champion!.deck[0].id, run.champion!.deck[1].id),
    ).toBe(run);
    expect(run).toEqual(before);
    const skipped = skipExchange(run);
    expect(skipped.champion!.deck).toEqual(run.champion!.deck);
    expect(skipped.exchangesLeft).toBe(1);
    expect(skipExchange(skipped).phase).toBe("battle");
    expect(skipExchange(skipExchange(skipped))).toEqual(skipExchange(skipped));
  });
});
it("初戦から3戦目まで毎回2機会があり、交換済み5枚だけを次の王へ継承する", () => {
  let run = newRun(91, true);
  for (const style of Object.keys(STYLES) as Style[]) {
    run = chooseStyle(previewStyle(run, style), style, "specialized");
    const before = run.champion!;
    run = exchangeCard(run, run.offered![0], before.deck[0].id);
    run = skipExchange(run);
    const deck = run.champion!.deck;
    run = settleRun(run, "player");
    if (run.wins < 3) {
      run = nextHero(run);
      expect(run.king.deck).toEqual(deck);
      expect(run.king.building).toBe(true);
      expect(run.king.initialBag).toEqual(before.initialBag);
    }
  }
  expect(run.wins).toBe(3);
  expect(run.phase).toBe("end");
});
