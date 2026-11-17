import { describe, it, expect } from "vitest";
import {
  createBattle,
  endTurn,
  finishDrawing,
  play,
  convert,
  canPlay,
  bossStep,
  type Battle,
  type Color,
} from "./battle";
function mana(s: Battle, colors: Color[], old = false) {
  s[s.turn].mana = colors.map((color, i) => ({ id: 100 + i, color, old }));
  return s;
}
function cycle(s: Battle) {
  s = finishDrawing(endTurn(s, []));
  return endTurn(s, []);
}
describe("mana battle rules", () => {
  it("draws without replacement, leaves empty bag, refills before next draw", () => {
    let s = createBattle(42);
    for (let t = 0; t < 3; t++) {
      expect(s.player.bag.length).toBe(6 - t * 3);
      if (t < 2) s = cycle(s);
    }
    expect(s.player.bag).toHaveLength(0);
    s = cycle(s);
    expect(s.player.bag).toHaveLength(6);
  });
  it("reserves exactly one boss token, then draws only two", () => {
    const s = createBattle(7),
      reserved = s.boss.drawn[0];
    expect(s.boss.bag).toHaveLength(8);
    const n = endTurn(s, []);
    expect(n.boss.bag).toHaveLength(6);
    expect(n.boss.drawn).toHaveLength(3);
    expect(n.boss.drawn[0]).toEqual(reserved);
    expect(new Set(n.boss.mana.map((m) => m.id)).size).toBe(3);
    expect(n.phase).toBe("drawing");
    expect(n.boss.used).toEqual([]);
  });
  it("requires colored costs and limits cards to once, spends carried first", () => {
    let s = mana(createBattle(1), ["red", "red"]);
    s.player.mana[1].old = true;
    expect(canPlay(s, 4)).toBe(false);
    s = play(s, 0);
    expect(s.boss.hp).toBe(26);
    expect(s.player.mana[0].old).toBe(false);
    expect(play(s, 0)).toBe(s);
  });
  it("saves at most two fresh tokens and expires carry, including converted carry", () => {
    let s = mana(createBattle(1), ["red", "blue", "yellow"]);
    expect(endTurn(s, [100, 101, 102])).toBe(s);
    s = endTurn(s, [100, 101]);
    expect(s.player.pool).toHaveLength(2);
    s = endTurn(finishDrawing(s), []);
    expect(s.player.mana.filter((m) => m.old)).toHaveLength(2);
    s = convert(s, 100, "yellow");
    expect(endTurn(s, [100])).toBe(s);
    s = endTurn(s, []);
    expect(s.player.pool).toHaveLength(0);
    expect(s.player.mana).toHaveLength(0);
  });
  it("conversion changes no bag count and uses only two actual changes", () => {
    let s = mana(createBattle(1), ["red"]);
    const bag = [...s.player.bag];
    expect(convert(s, 100, "red")).toBe(s);
    s = convert(s, 100, "blue");
    s = convert(s, 100, "yellow");
    expect(s.player.conversions).toBe(0);
    expect(convert(s, 100, "red")).toBe(s);
    expect(s.player.bag).toEqual(bag);
  });
  it("amplifies damage with floor and expires unused amplification", () => {
    let s = mana(createBattle(1), ["yellow", "red", "red"]);
    s = play(play(s, 3), 1);
    expect(s.boss.hp).toBe(17);
    s = mana(createBattle(1), ["yellow"]);
    s = play(s, 3);
    s = endTurn(s, []);
    expect(s.player.amp).toBe(false);
  });
  it("amplifies both return effects and expires defenses next own turn", () => {
    let s = mana(createBattle(1), ["yellow", "red", "blue"]);
    s = play(play(s, 3), 4);
    expect(s.player.barrier).toBe(6);
    expect(s.player.counter).toBe(9);
    s = endTurn(finishDrawing(endTurn(s, [])), []);
    expect(s.player.barrier).toBe(0);
    expect(s.player.counter).toBe(0);
  });
  it("all barriers trigger cumulative capped counter; counters use barrier without recursion", () => {
    let s = mana(createBattle(1), ["red", "blue", "blue"]);
    s = play(play(s, 2), 4);
    s = finishDrawing(endTurn(s, []));
    s = mana(s, ["red", "red", "red"]);
    s.boss.barrier = 2;
    s.boss.counter = 6;
    s = play(s, 0);
    expect(s.player.barrier).toBe(6);
    expect(s.boss.hp).toBe(28);
    expect(s.player.counter).toBe(2);
    expect(s.player.hp).toBe(30);
    s = play(s, 1);
    expect(s.player.counter).toBe(0);
    expect(s.player.hp).toBe(27);
    expect(s.boss.hp).toBe(26);
  });
  it("boss attacks barriers, progresses through action and saves", () => {
    let s = finishDrawing(endTurn(createBattle(1), []));
    s = mana(s, ["red", "red", "red"]);
    s.player.barrier = 20;
    let actions = 0;
    while (s.turn === "boss" && !s.result && actions++ < 20) s = bossStep(s);
    expect(actions).toBeLessThan(20);
    expect(s.player.barrier).toBe(0);
    expect(s.log.some((l) => l.includes("ボス：重撃"))).toBe(true);
    expect(s.round).toBe(2);
  });
  it("boss prioritizes a lethal sequence and can use conversion", () => {
    let s = finishDrawing(endTurn(createBattle(1), []));
    s = mana(s, ["yellow", "red", "blue"]);
    s.player.hp = 6;
    for (let i = 0; i < 12 && !s.result && s.turn === "boss"; i++)
      s = bossStep(s);
    expect(s.result).toBe("boss");
  });
  it("resolves death after counter and prevents further operations; restart resets", () => {
    let s = mana(createBattle(1), ["red"]);
    s.player.hp = 1;
    s.boss.hp = 1;
    s.boss.barrier = 1;
    s.boss.counter = 1;
    s = play(s, 0);
    expect(s.result).toBe("draw");
    expect(play(s, 1)).toBe(s);
    expect(endTurn(s, [])).toBe(s);
    const n = createBattle(1);
    expect(n.player.hp).toBe(30);
    expect(n.player.conversions).toBe(2);
    expect(n.result).toBe(null);
    expect(n.player.used).toEqual([]);
  });
  it("seeded full battles preserve counts and terminate", () => {
    for (let seed = 1; seed <= 20; seed++) {
      let s = createBattle(seed);
      for (let i = 0; i < 500 && !s.result; i++) {
        if (s.turn === "boss") s = bossStep(s);
        else {
          const card = [3, 1, 0, 4, 2].find((c) => canPlay(s, c));
          s =
            card === undefined
              ? endTurn(
                  s,
                  s.player.mana
                    .filter((m) => !m.old)
                    .slice(0, 2)
                    .map((m) => m.id),
                )
              : play(s, card);
        }
        expect(s.player.hp).toBeGreaterThanOrEqual(0);
        expect(s.boss.hp).toBeGreaterThanOrEqual(0);
        expect(s.player.pool.length).toBeLessThanOrEqual(2);
      }
      expect(s.result).not.toBe(null);
    }
  });
});

import { bossManaSlots } from './battle';
it('conversion-only lethal beats nonlethal cards and respects limits',()=>{
 let s=mana(finishDrawing(endTurn(createBattle(1),[])),['red','blue','yellow']);
 s.player.hp=8;s.boss.conversions=1;
 const n=bossStep(s);expect(n.boss.conversions).toBe(0);expect(n.boss.used).toEqual([]);
 s=bossStep(n);expect(s.result).toBe('boss');expect(s.boss.used).toEqual([1]);expect(s.boss.mana).toHaveLength(1);
});
it('lethal without conversion preserves charges; zero charges never converts',()=>{
 let s=mana(finishDrawing(endTurn(createBattle(1),[])),['red','red']);s.player.hp=8;
 expect(bossStep(s).boss.conversions).toBe(2);expect(bossStep(s).result).toBe('boss');
 s=mana(s,['red','blue','yellow']);s.boss.conversions=0;
 expect(bossStep(s).boss.conversions).toBe(0);
});
it('live boss slots reflect conversion and consumption, keep three slots and exclude carry',()=>{
 let s=createBattle(2);expect(bossManaSlots(s).filter(Boolean)).toHaveLength(1);
 s=finishDrawing(endTurn(s,[]));expect(bossManaSlots(s).filter(Boolean)).toHaveLength(3);
 const id=s.boss.mana[0].id;const color=s.boss.mana[0].color==='red'?'blue':'red';
 s=convert(s,id,color);expect(bossManaSlots(s).find(m=>m?.id===id)?.color).toBe(color);
 s=mana(s,['red','red','blue']);s.boss.mana[2].old=true;
 s=play(s,1);expect(bossManaSlots(s)).toEqual([undefined,undefined,undefined]);expect(s.boss.mana).toHaveLength(1);
});
