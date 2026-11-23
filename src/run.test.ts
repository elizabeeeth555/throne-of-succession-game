import { describe, expect, it } from "vitest";
import {
  BAG_CHOICES,
  bagCounts,
  initialBag,
  newRun,
  previewStyle,
  backToStyles,
  chooseStyle,
  canChooseStyle,
  settleRun,
  nextHero,
  type BagChoice,
} from "./run";
import { createBattle, endTurn } from "./battle/engine";
import { draw } from "./battle/mana";
import { STYLES, type Style } from "./battle/rules";
import { initialEvents } from "./telemetry/events";
const styles = Object.keys(STYLES) as Style[];
const counts = (colors: string[]) =>
  Object.fromEntries(
    ["red", "blue", "yellow"].map((c) => [
      c,
      colors.filter((x) => x === c).length,
    ]),
  );

describe("流派詳細の確定境界", () => {
  it("閲覧と戻るで名前・seed・使用履歴・英雄を変更しない", () => {
    const run = newRun(987);
    for (const style of styles) {
      const detail = previewStyle(run, style);
      expect(detail.phase).toBe("detail");
      expect(detail.champion).toBeUndefined();
      expect(detail.hero).toBe(run.hero);
      expect(detail.seed).toBe(run.seed);
      expect(detail.used).toEqual(run.used);
      expect(detail.usedStyles).toEqual([]);
      expect(backToStyles(detail)).toEqual({
        ...run,
        selectedStyle: undefined,
      });
      expect(chooseStyle(run, style)).toBe(run);
    }
  });
  it("確定時にも使用済み流派・別の流派・不正な袋・不正な流派を拒否する", () => {
    let run = chooseStyle(previewStyle(newRun(4), "力"), "力", "specialized");
    run = nextHero(settleRun(run, "player"));
    expect(previewStyle(run, "力")).toBe(run);
    const detail = previewStyle(run, "護");
    expect(chooseStyle(detail, "力")).toBe(detail);
    expect(chooseStyle(detail, "技")).toBe(detail);
    expect(chooseStyle(detail, "護", "unknown" as BagChoice)).toBe(detail);
    expect(previewStyle(run, "unknown" as Style)).toBe(run);
    expect(chooseStyle({ ...detail, selectedStyle: "力" }, "力").phase).toBe(
      "detail",
    );
  });
});

describe.each(styles)("%sの袋選択と戦闘記録", (style) => {
  it.each(BAG_CHOICES)(
    "%sは9個、実抽選・再補充・陣営別ログに一致する",
    (choice) => {
      const run = chooseStyle(previewStyle(newRun(5), style), style, choice);
      const hero = run.champion!;
      expect(hero.initialBag).toHaveLength(9);
      expect(counts(hero.initialBag)).toEqual(bagCounts(style, choice));
      const b = createBattle(5, { player: hero, boss: run.king });
      expect(counts(run.king.initialBag)).toEqual({
        red: 3,
        blue: 3,
        yellow: 3,
      });
      expect(
        [...b.player.bag, ...b.player.drawn.map((m) => m.color)].sort(),
      ).toEqual([...hero.initialBag].sort());
      const first = initialEvents(b, 5, "test", "2026-11-22T00:00:00Z")[0];
      if (first.event_type !== "battle_started") throw Error("start");
      expect(first.payload.initial_bags.player).toEqual(
        bagCounts(style, choice),
      );
      expect(first.payload.initial_bags.boss).toEqual({
        red: 3,
        blue: 3,
        yellow: 3,
      });
      b.player.bag = [];
      const tokens = draw(b, "player", 9);
      expect(counts(tokens.map((m) => m.color))).toEqual(
        bagCounts(style, choice),
      );
      expect(b.player.bag).toHaveLength(0);
      expect(draw(b, "player", 1)).toHaveLength(1);
      expect(b.player.bag).toHaveLength(8);
      b.player.bag = ["blue"];
      const refill = draw(b, "player", 3);
      expect(refill[0].color).toBe("blue");
      expect(b.player.bag).toHaveLength(7);
    },
  );
});

it("特化袋の試遊値は力4/2/3・護3/4/2・技2/3/4", () => {
  expect(counts(initialBag("力", "specialized"))).toEqual({
    red: 4,
    blue: 2,
    yellow: 3,
  });
  expect(counts(initialBag("護", "specialized"))).toEqual({
    red: 3,
    blue: 4,
    yellow: 2,
  });
  expect(counts(initialBag("技", "specialized"))).toEqual({
    red: 2,
    blue: 3,
    yellow: 4,
  });
});
it("全6順序と袋8組合せで3戦クリアし、全使用済み流派を拒否・選択袋を継承する", () => {
  for (const a of styles)
    for (const b of styles.filter((s) => s !== a)) {
      const order = [a, b, styles.find((s) => s !== a && s !== b)!];
      for (let mask = 0; mask < 8; mask++) {
        let run = newRun(700 + mask);
        for (let i = 0; i < 3; i++) {
          for (const used of run.usedStyles)
            expect(canChooseStyle(run, used)).toBe(false);
          const choice = mask & (1 << i) ? "specialized" : "balanced";
          run = chooseStyle(previewStyle(run, order[i]), order[i], choice);
          const champion = structuredClone(run.champion!);
          const previousSeed = run.seed,
            previousNames = [...run.used];
          // 一時的なHP・残袋・プールを持った戦闘と、継承人物を切り離す。
          const fight = createBattle(22, {
            player: run.champion!,
            boss: run.king,
          });
          fight.player.hp = 1;
          fight.player.barrier = 99;
          fight.player.pool = [{ id: 999, color: "red", old: false }];
          fight.player.bag = [];
          run = settleRun(run, "player");
          expect(settleRun(run, "player")).toBe(run);
          if (i < 2) {
            run = nextHero(run);
            expect(run.king).toEqual(champion);
            const fresh = createBattle(23, { boss: run.king });
            expect(fresh.boss.hp).toBe(40);
            expect(fresh.boss.pool).toHaveLength(0);
            expect(fresh.boss.used).toHaveLength(0);
            expect(fresh.boss.barrier).toBe(0);
            expect(
              counts([
                ...fresh.boss.bag,
                ...fresh.boss.drawn.map((m) => m.color),
              ]),
            ).toEqual(bagCounts(order[i], choice));
            const e = initialEvents(
              fresh,
              23,
              "test",
              "2026-11-22T00:00:00Z",
            )[0];
            if (e.event_type === "battle_started")
              expect(e.payload.initial_bags.boss).toEqual(
                bagCounts(order[i], choice),
              );
          } else {
            expect(run.phase).toBe("end");
            expect(run.seed).toBe(previousSeed);
            expect(run.used).toEqual(previousNames);
            expect(nextHero(run)).toBe(run);
          }
        }
        expect(run.wins).toBe(3);
        expect(run.usedStyles).toEqual(order);
        expect(new Set(run.used).size).toBe(4);
        expect(newRun(1).usedStyles).toEqual([]);
      }
    }
});
it("3個保存の禁止と持越し期限は袋パターンによらず維持する", () => {
  for (const style of styles)
    for (const choice of BAG_CHOICES) {
      const r = chooseStyle(previewStyle(newRun(1), style), style, choice);
      const b = createBattle(1, { player: r.champion! });
      expect(
        endTurn(
          b,
          b.player.mana.map((m) => m.id),
        ),
      ).toBe(b);
    }
});
