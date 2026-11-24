import { describe, it, expect } from "vitest";
import {
  CARDS,
  createBattle,
  endTurn,
  finishDrawing,
  play,
  canPlay,
  type Battle,
  type Color,
} from "./index";
import { legalPayments, payment, validPayment } from "./mana";
import { legalCardActions } from "./legalActions";
import { AI_SEARCH_LIMITS, bossStep, searchBossAction } from "./bossAI";

function boss(colors: Color[], hp = 40): Battle {
  const s = finishDrawing(endTurn(createBattle(19), []));
  s.boss.mana = colors.map((color, i) => ({ id: 100 + i, color, old: false }));
  s.player.hp = hp;
  return s;
}
const index = (id: string) => CARDS.findIndex((c) => c.id === id);

describe("カードに依存しない合法支払い", () => {
  it("固定色・anyを混ぜた支払いを集合として列挙し、同じ順列を重複しない", () => {
    const s = boss(["red", "blue", "yellow"]);
    expect([...legalPayments(s.boss.mana, ["yellow", "any"])]).toEqual([
      [100, 102],
      [101, 102],
    ]);
    expect([...legalPayments(s.boss.mana, ["any", "yellow"])]).toEqual([
      [100, 102],
      [101, 102],
    ]);
    expect([...legalPayments(s.boss.mana, ["red", "blue"])]).toEqual([
      [100, 101],
    ]);
    expect([...legalPayments(s.boss.mana, ["any", "any"])]).toHaveLength(3);
    expect([...legalPayments(s.boss.mana, [])]).toEqual([[]]);
  });
  it("黄黄・同色複数・持ち越しと新規を区別し、自動支払いは持ち越し優先", () => {
    const s = boss(["yellow", "yellow", "blue", "blue"]);
    s.boss.mana[1].old = true;
    s.boss.mana[3].old = true;
    const pairs = [...legalPayments(s.boss.mana, ["yellow", "any"])];
    expect(pairs).toEqual([
      [100, 101],
      [100, 102],
      [100, 103],
      [101, 102],
      [101, 103],
    ]);
    expect(payment(s.boss.mana, ["yellow", "any"])).toEqual([101, 103]);
    expect([...legalPayments(s.boss.mana, ["blue", "blue"])]).toEqual([
      [102, 103],
    ]);
    expect(validPayment(s.boss.mana, ["yellow", "any"], [101, 100])).toBe(true);
  });
  it("不正ID・重複ID・不足色・多すぎる支払いをエンジンでも拒否する", () => {
    const s = boss(["red", "blue", "yellow"]);
    const snapshot = structuredClone(s);
    for (const ids of [
      [100, 100],
      [100, 999],
      [100],
      [100, 101],
      [100, 101, 102],
    ])
      expect(play(s, index("amplify"), ids)).toBe(s);
    expect(play(s, index("slash"), [101])).toBe(s);
    expect(play(s, index("slash"), [100, 102])).toBe(s);
    expect(play(s, index("heavy"), [100, 101])).toBe(s);
    const used = play(s, index("slash"), [100]);
    expect(play(used, index("slash"), [100])).toBe(used);
    const drawing = { ...s, phase: "drawing" as const };
    expect(play(drawing, index("slash"), [100])).toBe(drawing);
    expect(s).toEqual(snapshot);
  });
  it("増幅のプレイヤー明示選択・状態不変と、通常カードの自動支払いを維持する", () => {
    const s = createBattle(1);
    s.player.mana = boss(["red", "blue", "yellow"]).boss.mana;
    expect(play(s, index("amplify"))).toBe(s);
    expect(play(s, index("amplify"), [100, 101])).toBe(s);
    const next = play(s, index("amplify"), [101, 102]);
    expect(next.player.mana.map((m) => m.id)).toEqual([100]);
    expect(s.player.amp).toBe(false);
    expect(s.player.used).toEqual([]);
    expect(play(s, index("slash")).boss.hp).toBe(34);
  });
});

describe("支払いとカード順序を一貫して探索・実行する", () => {
  it.each([40, 12])("相手HP%dで黄青増幅→赤斬撃を通常・勝利探索に使う", (hp) => {
    const s = boss(["red", "blue", "yellow"], hp);
    expect([...legalCardActions(s)]).toContainEqual({
      cardIndex: index("amplify"),
      manaIds: [101, 102],
    });
    const result = searchBossAction(s);
    expect(result.action).toEqual({
      cardIndex: index("amplify"),
      manaIds: [101, 102],
    });
    const next = bossStep(s);
    expect(next).toEqual(
      play(s, result.action!.cardIndex, result.action!.manaIds),
    );
    expect(next.boss.mana.map((m) => m.id)).toEqual([100]);
    const hit = bossStep(next);
    expect(hit.player.hp).toBe(hp - 12);
    expect(hit.boss.used).toEqual([index("amplify"), index("slash")]);
    expect(hit.result).toBe(hp === 12 ? "boss" : null);
  });
  it("支払いによる後続の合法性と、カード順序による結果の違いを計算する", () => {
    const s = boss(["red", "blue", "yellow"]);
    const bad = play(s, index("amplify"), [100, 102]);
    expect(canPlay(bad, index("slash"))).toBe(false);
    const good = play(s, index("amplify"), [101, 102]);
    expect(canPlay(good, index("slash"))).toBe(true);
    expect(play(good, index("slash"), [100]).player.hp).toBe(28);
    const reversed = play(
      play(s, index("slash"), [100]),
      index("amplify"),
      [101, 102],
    );
    expect(reversed.player.hp).toBe(34);
  });
  it("IDの違いだけを統合しても、期限の違いと勝利候補を失わない", () => {
    const s = boss(["red", "red", "yellow", "yellow", "blue"], 18);
    s.boss.mana[0].old = true;
    s.boss.mana[2].old = true;
    const r = searchBossAction(s);
    expect(r.merged).toBeGreaterThan(0);
    expect(r.score).toBe(Infinity);
    let current = s;
    for (let i = 0; i < 5 && !current.result; i++) current = bossStep(current);
    expect(current.result).toBe("boss");
    // 全候補を統合しない小規模な参照探索でも同じ最大スコアへ到達する。
    let win = false;
    function visit(state: Battle) {
      if (state.result === "boss") {
        win = true;
        return;
      }
      for (const a of legalCardActions(state))
        visit(play(state, a.cardIndex, a.manaIds));
    }
    visit(s);
    expect(win).toBe(true);
  });
  it("少ない探索上限でも合法な初手を返し、同じ設定で再現する", () => {
    const s = boss(["red", "blue", "yellow"]);
    const limits = { maxTransitions: 1, maxDepth: 1 };
    const r = searchBossAction(s, limits);
    expect(r.cutoff).toBe(true);
    expect(r.transitions).toBe(1);
    expect(r).toEqual(searchBossAction(structuredClone(s), limits));
    expect(r.action).toBeDefined();
    expect(play(s, r.action!.cardIndex, r.action!.manaIds)).not.toBe(s);
    const noActions = boss(["yellow"]);
    expect(searchBossAction(noActions).action).toBeUndefined();
    expect(bossStep(noActions).turn).toBe("player");
  });
  it("現在のHP・反撃リスクを評価し、無意味な致死攻撃より合法な終了を選べる", () => {
    const s = boss(["red"]);
    s.boss.hp = 1;
    s.player.barrier = 10;
    s.player.counter = 8;
    expect(searchBossAction(s).action).toBeUndefined();
    expect(bossStep(s).turn).toBe("player");
  });
  it("結界展延中の高バリアは迎撃を受けても削り、通常失効・致死反撃なら控える", () => {
    const s = boss(["red", "red"]);
    s.player.barrier = 24;
    s.player.barrierCarry = true;
    s.player.counter = 8;
    s.player.counterIgnoresBarrier = true;
    const snapshot = structuredClone(s);
    const attack = searchBossAction(s);
    expect(attack.action?.cardIndex).toBe(index("heavy"));
    expect(attack.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
    const hit = bossStep(s);
    expect(hit.player.barrier).toBe(12);
    expect(hit.boss.hp).toBe(32);
    expect(s).toEqual(snapshot);

    const expiring = structuredClone(s);
    expiring.player.barrierCarry = false;
    expect(searchBossAction(expiring).action).toBeUndefined();

    const noCounter = structuredClone(expiring);
    noCounter.player.counter = 0;
    expect(searchBossAction(noCounter).action?.cardIndex).toBe(index("heavy"));

    const lethal = structuredClone(s);
    lethal.boss.hp = 7;
    expect(searchBossAction(lethal).action).toBeUndefined();
    expect(bossStep(lethal).result).not.toBe("player");
  });
  it("新しいIDのカード定義を模擬追加してもAI専用分岐なしで利用できる", () => {
    const cards = CARDS as unknown as Array<{
      id: string;
      name: string;
      cost: readonly (Color | "any")[];
      damage: number;
      barrier: number;
      counter: number;
      icon: string;
    }>;
    const before = [...cards];
    try {
      cards.push({
        id: "test-only-strike",
        name: "試験専用",
        cost: ["blue", "any"],
        damage: 20,
        barrier: 0,
        counter: 0,
        icon: "",
      });
      const s = boss(["blue", "red"], 20);
      const r = searchBossAction(s);
      expect(r.action).toEqual({
        cardIndex: cards.length - 1,
        manaIds: [100, 101],
      });
      expect(bossStep(s).result).toBe("boss");
    } finally {
      cards.splice(0, cards.length, ...before);
    }
  });
});

it("0〜5マナの全色構成・期限混在・戦闘状態で上限内に終了する", () => {
  const samples: number[] = [],
    work: number[] = [];
  let count = 0,
    cutoffs = 0,
    maxStates = 0;
  for (let red = 0; red <= 5; red++)
    for (let blue = 0; blue <= 5 - red; blue++)
      for (let yellow = 0; yellow <= 5 - red - blue; yellow++) {
        const colors: Color[] = [
          ...Array<Color>(red).fill("red"),
          ...Array<Color>(blue).fill("blue"),
          ...Array<Color>(yellow).fill("yellow"),
        ];
        for (let mask = 0; mask < 2 ** colors.length; mask++) {
          const s = boss(colors);
          s.boss.mana.forEach((m, i) => (m.old = !!(mask & (1 << i))));
          s.boss.hp = mask % 2 ? 12 : 40;
          s.player.barrier = mask % 3 ? 0 : 8;
          s.player.counter = mask % 3 ? 0 : 8;
          const start = performance.now(),
            r = searchBossAction(s);
          samples.push(performance.now() - start);
          work.push(r.transitions);
          count++;
          cutoffs += Number(r.cutoff);
          maxStates = Math.max(maxStates, r.states);
          expect(r.transitions).toBeLessThanOrEqual(
            AI_SEARCH_LIMITS.maxTransitions,
          );
          if (r.action)
            expect(play(s, r.action.cardIndex, r.action.manaIds)).not.toBe(s);
        }
      }
  samples.sort((a, b) => a - b);
  console.info(
    "AI探索計測",
    JSON.stringify({
      cases: count,
      maxTransitions: Math.max(...work),
      maxStates,
      cutoffs,
      p95_ms: samples[Math.floor(samples.length * 0.95)],
      max_ms: samples.at(-1),
      total_ms: samples.reduce((a, b) => a + b, 0),
    }),
  );
  expect(cutoffs).toBe(0);
});

it("模擬カードプールが増えても仕事量上限で打ち切り、合法な初手を再現する", () => {
  const cards = CARDS as unknown as Array<{
    id: string;
    name: string;
    cost: readonly Color[];
    damage: number;
    barrier: number;
    counter: number;
    icon: string;
  }>;
  const original = [...cards];
  try {
    for (let i = 0; i < 24; i++)
      cards.push({
        id: `test-only-${i}`,
        name: "試験専用",
        cost: [],
        damage: 1,
        barrier: 0,
        counter: 0,
        icon: "",
      });
    const state = boss([]);
    const result = searchBossAction(state);
    expect(result.cutoff).toBe(true);
    expect(result.transitions).toBe(AI_SEARCH_LIMITS.maxTransitions);
    expect(result).toEqual(searchBossAction(structuredClone(state)));
    expect(result.action).toBeDefined();
    expect(
      play(state, result.action!.cardIndex, result.action!.manaIds),
    ).not.toBe(state);
  } finally {
    cards.splice(0, cards.length, ...original);
  }
});

import { BattleController } from "../telemetry/recorder";
import type { BattleRecord } from "../telemetry/events";

it("AIの試算は計測せず、採用された支払いIDだけを既存イベントへ記録する", () => {
  const state = createBattle(17);
  state.boss.drawn = [{ id: 100, color: "red", old: false }];
  state.boss.bag = ["blue", "yellow"];
  state.nextId = 101;
  let saved: BattleRecord | undefined,
    id = 0;
  const controller = new BattleController(state, 17, {
    id: () => `ai-test-${++id}`,
    now: () => 0,
    sessionId: "session",
    buildId: "test",
    save: (r) => {
      saved = structuredClone(r);
    },
    notify: (message) => {
      throw Error(message);
    },
  });
  controller.dispatch({ type: "end-turn", manaIds: [] });
  controller.dispatch({ type: "boss-step" });
  const count = saved!.events.length;
  for (let i = 0; i < 100; i++) searchBossAction(controller.state);
  expect(saved!.events).toHaveLength(count);
  controller.dispatch({ type: "boss-step" });
  controller.dispatch({ type: "boss-step" });
  const cards = saved!.events.filter((e) => e.event_type === "card_played");
  expect(cards).toHaveLength(2);
  expect(cards[0].payload.card_id).toBe("amplify");
  expect(cards[0].payload.consumed.map((m) => m.color).sort()).toEqual([
    "blue",
    "yellow",
  ]);
  expect(cards[1].payload.card_id).toBe("slash");
  expect(cards[1].payload.consumed.map((m) => m.id)).toEqual([100]);
  expect(cards[1].payload.changes.player.after.hp).toBe(28);
});
