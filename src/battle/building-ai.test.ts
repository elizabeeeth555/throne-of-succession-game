import { expect, it, vi } from "vitest";
import * as engine from "./engine";
import { BUILDING_CARDS } from "./buildingRules";
import { createBattle, play, endTurn, finishDrawing, deckOf } from "./engine";
import { searchBossAction, bossStep, AI_SEARCH_LIMITS } from "./bossAI";
import { legalCardActions } from "./legalActions";
import { newRun, chooseStyle, previewStyle, nextHero, settleRun } from "../run";
import { skipExchange, exchangeCard } from "../deckbuilding";
import type { Battle, Color, ManaColor } from "./types";
import { reorganizationPreview } from "./mana";
import { transitionEvents } from "../telemetry/events";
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

function bossFixture(ids: string[], colors: ManaColor[]) {
  const deck = ids.map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
  const s = finishDrawing(
    endTurn(createBattle(14, {
      boss: { deck, initialBag: bag, name: "王", building: true },
    }), []),
  );
  s.boss.mana = colors.map((color, i) => ({
    id: 100 + i,
    color,
    old: i < 2,
  }));
  return s;
}

// 最大5回のカード使用と終了操作だけで、自ターンから必ず抜けられることを確認する。
function verifyBossTurn(initial: Battle) {
  let s = initial;
  const played: { id: string; after: Battle }[] = [];
  for (let step = 0; step < 6 && s.turn === "boss" && !s.result; step++) {
    const before = structuredClone(s);
    const decision = searchBossAction(s);
    expect(decision.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
    expect(searchBossAction(before)).toEqual(decision);
    const next = bossStep(s);
    expect(bossStep(before)).toEqual(next);
    expect(s).toEqual(before);
    expect(next).not.toBe(s);
    if (decision.action) {
      const a = decision.action;
      expect([...legalCardActions(s)]).toContainEqual(a);
      expect(next).toEqual(play(s, a.cardIndex, a.manaIds, a.options));
      expect(next.lastAction!.paid.map((m) => m.id).sort()).toEqual(
        [...a.manaIds].sort(),
      );
      played.push({ id: deckOf(s)[a.cardIndex].id, after: next });
    } else {
      expect(next.boss.pool.length).toBeLessThanOrEqual(2);
      expect(next.boss.pool.every((m) =>
        s.boss.mana.some((available) => available.id === m.id && !available.old),
      )).toBe(true);
    }
    s = next;
  }
  expect(s.turn !== "boss" || !!s.result).toBe(true);
  return { state: s, played };
}

it("実戦のカード使用が拒否されても再試行せず、合法な新規マナだけを保存してターンを終える", () => {
  const s = bossFixture(
    ["slash", "heavy", "guard", "ignite", "amplify"],
    ["red", "yellow", "white", "blue", "red"],
  );
  expect(searchBossAction(s).action).toBeDefined();
  const before = structuredClone(s);
  const realPlay = engine.play;
  let rejected = 0;
  // 探索の仮実行は実エンジンを使い、最終適用だけを拒否する障害注入。
  // 通常の合法状態で進行停止が再現したことを意味しない。
  const spy = vi.spyOn(engine, "play").mockImplementation((state, ...args) => {
    if (state === s) {
      rejected++;
      return state;
    }
    return realPlay(state, ...args);
  });
  let next: Battle;
  try {
    next = bossStep(s);
  } finally {
    spy.mockRestore();
  }
  expect(rejected).toBe(1);
  expect(next).toEqual(endTurn(s, [102, 104]));
  expect(next.turn).toBe("player");
  expect(next.boss.used).toEqual(s.boss.used);
  expect(next.boss.pool.map((m) => m.id)).toEqual([102, 104]);
  expect(next.result).toBeNull();
  expect(s).toEqual(before);
  const events = transitionEvents(s, next, 0);
  expect(events.map((e) => e.event_type)).toEqual(["turn_ended", "turn_started"]);
  expect(events[0].payload).toMatchObject({ side: "boss", saved: next.boss.pool });
});

it("再編＋爆弾袋で仮探索と実戦の提示対象が異なっても、実際の候補を選んで進行する", () => {
  const s = bossFixture(
    ["reorganize", "royalSlash", "heavy", "finisher", "slash"],
    ["yellow"],
  );
  s.boss.bag = ["bomb", "blue", "blue"];
  s.boss.bagSlots = [0, 3, 4];
  s.seed = 7;
  const actual = reorganizationPreview(s).candidates;
  // 同じ公開内訳で、未来のシードを使わない探索側の代表状態。
  const simulated = reorganizationPreview({
    ...s,
    seed: 0,
    boss: { ...s.boss, bag: ["blue", "blue", "bomb"], bagSlots: [3, 4, 0] },
  }).candidates;
  expect(actual).not.toEqual(simulated);
  const stale = simulated.find((m) => !actual.some((a) => a.id === m.id))!;
  expect(stale).toBeDefined();
  expect(play(s, 0, [100], { targetId: stale.id, color: "red" })).toBe(s);
  const decision = searchBossAction(s);
  expect(decision.action?.cardIndex).toBe(0);
  expect(actual.some((m) => m.id === decision.action?.options?.targetId)).toBe(true);
  for (const seed of [1, 89, 99999]) {
    const other = searchBossAction({ ...s, seed });
    expect(other.action?.cardIndex).toBe(decision.action?.cardIndex);
    expect(other.action?.manaIds).toEqual(decision.action?.manaIds);
  }
  const { played } = verifyBossTurn(s);
  expect(played.map((p) => p.id)).toEqual(["reorganize"]);
  expect(played[0].after.lastAction!.offeredBag).toEqual(actual);
  expect(played[0].after.lastAction!.bagChanges![0].permanent).toBe(true);
});

it("白2個を異なる必要色へ割り当て、複色カードの支払い・実行・終了が一致する", () => {
  const s = bossFixture(
    ["deprive", "bombard", "royalSlash", "guard", "amplify"],
    ["white", "white"],
  );
  const { played } = verifyBossTurn(s);
  expect(played.map((p) => p.id)).toEqual(["deprive"]);
  const trace = played[0].after.lastAction!;
  expect(trace.paid.map((m) => m.color)).toEqual(["white", "white"]);
  expect(Object.values(trace.options.whiteColors!).sort()).toEqual(["blue", "yellow"]);
  expect(played[0].after.boss.mana).toEqual([]);
});

it("点火・調律・分岐術と白を含む多数の支払い候補も、上限内で合法に処理する", () => {
  const s = bossFixture(
    ["ignite", "tune", "branch", "slash", "heavy"],
    ["red", "blue", "yellow", "white", "yellow"],
  );
  expect([...legalCardActions(s)].length).toBeGreaterThan(15);
  const decision = searchBossAction(s);
  const other = structuredClone(s);
  other.seed = 99999;
  other.boss.bag.reverse();
  other.boss.bagSlots!.reverse();
  // 同じ公開内訳なら未公開の並び順・未来シードで初手を変えない。
  expect(searchBossAction(other).action).toEqual(decision.action);
  const { played } = verifyBossTurn(s);
  expect(played.some((p) => p.id === "ignite")).toBe(true);
  expect(played.some((p) => p.id === "branch")).toBe(true);
  expect(played.some((p) => p.after.lastAction!.returned.length === 1)).toBe(true);
});

it.each(["tune", "branch"] as const)(
  "%sの追加抽選と爆弾が共存しても、枠消失と合法な後続行動を再現できる",
  (card) => {
    const s = bossFixture(
      card === "tune"
        ? ["tune", "slash", "royalSlash", "barrierRelease", "zanshin"]
        : ["branch", "royalSlash", "barrierRelease", "zanshin", "heavy"],
      card === "tune" ? ["yellow", "blue"] : ["yellow", "yellow"],
    );
    s.boss.bag = ["bomb"];
    s.boss.bagSlots = [0];
    const decision = searchBossAction(s);
    expect(decision.action?.cardIndex).toBe(0);
    expect(searchBossAction({ ...s, seed: 99999 }).action).toEqual(decision.action);
    const { played } = verifyBossTurn(s);
    const after = played[0].after;
    expect(played[0].id).toBe(card);
    expect(after.lastAction!.drawn).toHaveLength(1);
    expect(after.lastAction!.drawn[0].color).toBe("bomb");
    expect(after.lastAction!.bombs![0].hpDamage).toBe(5);
    expect(after.boss.mana.every((m) => m.color !== "bomb")).toBe(true);
    expect(after.boss.hp).toBe(35);
    expect(after.boss.bag).toEqual([]);
  },
);

it.each([
  { seed: 4, style: "護", result: "player" },
  { seed: 1, style: "力", result: "boss" },
] as const)("実戦 seed=$seed / style=$style / result=$result をランへ渡し、継承または終了する", ({ seed, style, result }) => {
  let run = chooseStyle(previewStyle(newRun(seed, true), style), style);
  const originalDeck = run.champion!.deck;
  run = skipExchange(exchangeCard(run, run.offered![0], originalDeck[0].id));
  expect(run.champion!.deck).not.toEqual(originalDeck);
  const champion = run.champion!;
  let s = createBattle(seed, { player: champion, boss: run.king });
  expect([s.player.hp, s.boss.hp]).toEqual([40, 40]);
  // 通常の抽選と合法操作だけで決着させる。HP・勝敗・手元マナは書き換えない。
  for (let step = 0; step < 120 && !s.result; step++) {
    const before = s;
    if (s.turn === "boss") s = bossStep(s);
    else {
      const a = legalCardActions(s).next().value;
      s = a
        ? play(s, a.cardIndex, a.manaIds, a.options)
        : endTurn(s, s.player.mana.filter((m) => !m.old).slice(0, 2).map((m) => m.id));
    }
    expect(s).not.toBe(before);
  }
  expect(s.result).toBe(result);
  const settled = settleRun(run, s.result);
  expect(settled.result).toBe(s.result);
  if (s.result === "player") {
    expect(settled.phase).toBe("inherit");
    const inherited = nextHero(settled);
    expect(inherited.king).toEqual(champion);
    const nextStyle = style === "護" ? "力" : "護";
    const nextRun = skipExchange(skipExchange(
      chooseStyle(previewStyle(inherited, nextStyle), nextStyle),
    ));
    const next = createBattle(seed, { player: nextRun.champion!, boss: nextRun.king });
    expect(next.boss.deck).toEqual(champion.deck);
    expect(next.boss.initialBag).toEqual(champion.initialBag);
    expect([next.player.hp, next.boss.hp]).toEqual([40, 40]);
    expect(next.boss.used).toEqual([]);
  } else {
    expect(settled.phase).toBe("end");
    expect(settled.wins).toBe(0);
    expect(nextHero(settled)).toBe(settled);
    expect(previewStyle(settled, "護")).toBe(settled);
  }
});
