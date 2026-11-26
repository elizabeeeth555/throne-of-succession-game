import { describe, expect, it } from "vitest";
import { BUILDING_CARDS } from "./buildingRules";
import { CARDS, M2_CARDS, type Card } from "./rules";
import { canPlay, createBattle, deckOf, endTurn, finishDrawing, play } from "./engine";
import { draw, explode, unresolvedBombs } from "./mana";
import { bossStep, AI_SEARCH_LIMITS, searchBossAction } from "./bossAI";
import type { Battle, Color, ManaColor, Side } from "./types";
const bag: Color[] = ["red", "red", "red", "blue", "blue", "blue", "yellow", "yellow", "yellow"];
const opposite = (side: Side): Side => side === "player" ? "boss" : "player";
function setup(side: Side, id: string, colors: ManaColor[]) {
  const deck = [...new Set([id, "slash", "guard", "heavy", "ignite", "amplify"])].slice(0, 5)
    .map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
  const config = { deck, initialBag: bag, name: "構築", building: true };
  let s = createBattle(7, { player: config, boss: config });
  if (side === "boss") s = finishDrawing(endTurn(s, []));
  s[side].mana = colors.map((color, i) => ({ id: 100 + i, color, old: false }));
  return s;
}
const index = (s: Battle, id: string) => deckOf(s).findIndex((c) => c.id === id);

describe.each(["player", "boss"] as const)("%sのM2-017構築値", (side) => {
  it.each([
    { id: "slash", colors: ["red"], damage: 5, barrier: 0 },
    { id: "heavy", colors: ["red", "red"], damage: 11, barrier: 0 },
    { id: "guard", colors: ["blue"], damage: 0, barrier: 4 },
    { id: "intercept", colors: ["blue", "yellow"], damage: 0, barrier: 5 },
    { id: "barrierExtension", colors: ["yellow"], damage: 0, barrier: 3 },
    { id: "ignite", colors: ["yellow"], damage: 1, barrier: 0 },
    { id: "deprive", colors: ["yellow", "blue"], damage: 5, barrier: 4 },
    { id: "royalSlash", colors: ["red", "red", "red"], damage: 18, barrier: 0 },
    { id: "parry", colors: ["blue"], damage: 0, barrier: 3 },
  ])("$id の基本値・支払い・各ターン1回制限", ({ id, colors, damage, barrier }) => {
    const s = setup(side, id, colors as ManaColor[]), i = index(s, id);
    const n = play(s, i);
    expect(n[opposite(side)].hp).toBe(40 - damage);
    expect(n[side].barrier).toBe(barrier);
    expect(n[side].mana).toEqual([]);
    expect(n[side].used).toContain(i);
    expect(play(n, i)).toBe(n);
    if (id === "intercept") expect(n[side]).toMatchObject({ counter: 8, counterIgnoresBarrier: true });
  });
  it("防御4に斬撃5が1HP通り、連刃は有効な直接攻撃後に7になる", () => {
    let s = setup(side, "chainSlash", ["red", "red"]);
    s[opposite(side)].barrier = 4;
    s = play(s, index(s, "slash"));
    expect(s[opposite(side)]).toMatchObject({ hp: 39, barrier: 0 });
    s = play(s, index(s, "chainSlash"));
    expect(s[opposite(side)].hp).toBe(32);
  });
  it("護壁解放は8＋元バリアを計算し、全消費後に敵バリアと反撃を解決する", () => {
    for (const barrier of [0, 1, 7, 40]) {
      const s = setup(side, "barrierRelease", ["red", "yellow"]);
      s[side].barrier = barrier;
      s[side].counter = 8;
      s[opposite(side)].barrier = 5;
      s[opposite(side)].counter = 8;
      const n = play(s, index(s, "barrierRelease"));
      expect(n[side]).toMatchObject({ barrier: 0, hp: 35, counter: 8 });
      expect(n[opposite(side)].hp).toBe(Math.max(0, 40 - (8 + barrier - 5)));
      expect(n.log).toContain(`${side === "player" ? "自分" : "ボス"}：バリア${barrier}を全消費、基礎ダメージ${8 + barrier}`);
    }
  });
  it("盾打の3＋半分は14バリアで上限10になり、倍率・残心を適用しても消費は最大2", () => {
    for (const [barrier, base] of [[0, 3], [1, 3], [2, 4], [13, 9], [14, 10], [100, 10]]) {
      const s = setup(side, "shieldStrike", ["red"]);
      Object.assign(s[side], { barrier, amp: true, ampMultiplier: 1.5, ampTurns: 2, zanshinBonus: 2 });
      const n = play(s, index(s, "shieldStrike"));
      expect(n[opposite(side)].hp).toBe(40 - (Math.floor(base * 1.5) + 2));
      expect(n[side]).toMatchObject({ barrier: Math.max(0, barrier - 2), amp: false, zanshinBonus: 0 });
    }
  });
  it.each(["red", "blue", "yellow"] as const)("分岐術の %s 分岐は新数値で1回だけ追加抽選する", (color) => {
    const s = setup(side, "branch", ["yellow", color]);
    const n = play(s, index(s, "branch"), [100, 101]);
    expect(n[opposite(side)].hp).toBe(color === "red" ? 32 : color === "yellow" ? 36 : 40);
    expect(n[side].barrier).toBe(color === "blue" ? 7 : color === "yellow" ? 3 : 0);
    expect(n.lastAction!.drawn).toHaveLength(color === "yellow" ? 1 : 0);
    expect(n[side].mana).toHaveLength(color === "yellow" ? 1 : 0);
  });
  it("剥奪は保存マナがあれば5ダメージと1個破壊だけを行う", () => {
    const s = setup(side, "deprive", ["yellow", "blue"]);
    s[opposite(side)].pool = [{ id: 999, color: "red", old: false }];
    const n = play(s, index(s, "deprive"), [100, 101], { targetId: 999 });
    expect(n[opposite(side)]).toMatchObject({ hp: 35, pool: [] });
    expect(n[side].barrier).toBe(0);
    expect(n.lastAction!.destroyed).toHaveLength(1);
  });
  it("終撃は防御・補助を含む先行0〜4枚で4＋枚数×4、増幅は切捨て", () => {
    for (let prior = 0; prior <= 4; prior++) {
      const s = setup(side, "finisher", ["red", "red"]);
      s[side].used = [1, 2, 3, 4].slice(0, prior);
      Object.assign(s[side], { amp: true, ampMultiplier: 1.5, ampTurns: 2 });
      const n = play(s, index(s, "finisher"));
      expect(n[opposite(side)].hp).toBe(40 - Math.floor((4 + prior * 4) * 1.5));
    }
  });
  it("爆弾上限は2個で、行動中の爆発済み履歴は含めず不正操作は乱数不変", () => {
    for (const bombs of [0, 1, 2]) {
      const s = setup(side, "bombard", ["yellow", "red"]);
      const enemy = opposite(side);
      s[enemy].bag = [...Array<ManaColor>(bombs).fill("bomb"), "blue"];
      s[enemy].bagSlots = s[enemy].bag.map((_, i) => i);
      // プレイヤーのdrawnは常に解決済み。ボスの予約はここでは通常色にする。
      s[enemy].drawn = [{ id: 998, color: side === "boss" ? "bomb" : "red", old: false }];
      const before = structuredClone(s);
      const n = play(s, index(s, "bombard"));
      if (bombs === 2) expect(n).toBe(s);
      else {
        expect(n[enemy].bag.filter((c) => c === "bomb")).toHaveLength(bombs + 1);
        expect(n[enemy].refillBag).toEqual(before[enemy].refillBag);
      }
      expect(s).toEqual(before);
    }
  });
});

it("爆弾予告1＋袋1で上限、予告だけならもう1個設置できる", () => {
  const s = setup("player", "bombard", ["yellow", "red"]);
  s.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  s.boss.bag = ["blue"];
  s.boss.bagSlots = [3];
  const n = play(s, index(s, "bombard"));
  expect(unresolvedBombs(n, "boss")).toBe(2);
  const capped = structuredClone(s);
  capped.boss.bag = ["bomb", "blue"];
  capped.boss.bagSlots = [0, 3];
  expect(canPlay(capped, index(capped, "bombard"))).toBe(false);
  expect(play(capped, index(capped, "bombard"))).toBe(capped);
});
it("2個の爆発は各5ダメージで枠を消費し、バリア・プール・反撃・受け流しを独立に扱う", () => {
  const s = setup("player", "bombard", []);
  s.player.bag = ["bomb", "bomb", "red"];
  s.player.bagSlots = [0, 3, 6];
  Object.assign(s.player, { barrier: 6, counter: 8, parryPending: true, parryTriggered: false });
  s.player.pool = [{ id: 999, color: "white", old: true }];
  const drawn = draw(s, "player", 3);
  expect(drawn.filter((m) => m.color === "bomb")).toHaveLength(2);
  expect(s.drawEffects!.map((e) => e.absorbed).sort()).toEqual([1, 5]);
  expect(s.player).toMatchObject({ hp: 36, barrier: 0, counter: 8, parryTriggered: false, pool: [{ id: 999, color: "white", old: true }] });
  expect(s.player.bag).toEqual([]);
});
it("予約爆弾と開始追加抽選の爆弾を解決し、死後は3枠目を引かない", () => {
  const s = setup("player", "bombard", []);
  s.boss.hp = 6;
  s.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  s.boss.bag = ["bomb", "red"];
  s.boss.bagSlots = [0, 1];
  s.seed = 0;
  const n = endTurn(s, []);
  expect(n.result).toBe("player");
  expect(n.boss.drawn).toHaveLength(2);
  expect(n.drawEffects!.map((e) => e.hpDamage)).toEqual([5, 1]);
  expect(n.boss.bag).toEqual(["red"]);
  expect(bossStep(n)).toBe(n);
});
it("初代王への爆弾も構築PoCでは5、旧スコープは2のままでカード定義も不変", () => {
  const old = createBattle(1);
  explode(old, "boss", { id: 999, color: "bomb", old: false });
  expect(old.boss.hp).toBe(38);
  const current = createBattle(1, { player: { deck: BUILDING_CARDS.slice(0, 5), initialBag: bag, name: "英雄", building: true } });
  explode(current, "boss", { id: 999, color: "bomb", old: false });
  expect(current.boss.hp).toBe(35);
  const values = (cards: readonly Card[]) => ["slash", "heavy", "guard", "intercept", "ignite", "barrierExtension", "deprive"].map((id) => {
    const c = cards.find((c) => c.id === id);
    return c && [c.damage, c.barrier];
  });
  expect(values(CARDS)).toEqual([[6, 0], [12, 0], [0, 6], [0, 8], undefined, undefined, undefined]);
  expect(values(M2_CARDS)).toEqual([[6, 0], [14, 0], [0, 6], [0, 6], [3, 0], [0, 4], [6, 0]]);
  expect(values(BUILDING_CARDS)).toEqual([[5, 0], [11, 0], [0, 4], [0, 5], [1, 0], [0, 3], [5, 0]]);
});
it("継承ボスの新数値でも探索上限と合法行動を守り、実行する", () => {
  const s = setup("boss", "barrierRelease", ["red", "yellow"]);
  s.boss.barrier = 6;
  const decision = searchBossAction(s);
  expect(decision.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
  expect(decision.action).toBeDefined();
  const a = decision.action!;
  const n = bossStep(s);
  expect(n).toEqual(play(s, a.cardIndex, a.manaIds, a.options));
  expect(n.player.hp).toBeLessThan(40);
});
