import { describe, it, expect } from "vitest";
import {
  CARDS,
  bossManaSlots,
  createBattle,
  endTurn,
  finishDrawing,
  play as rawPlay,
  convert,
  canPlay,
  bossStep,
  type Battle,
  type Color,
} from "./index";
// Existing automatic-payment scenarios now provide an explicit legal player choice.
function play(s: Battle, index: number) {
  if (s.turn === "player" && CARDS[index]?.id === "amplify") {
    const yellow = s.player.mana.find((m) => m.color === "yellow");
    const other = s.player.mana.find((m) => m.id !== yellow?.id);
    return rawPlay(s, index, yellow && other ? [yellow.id, other.id] : []);
  }
  return rawPlay(s, index);
}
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
    expect(s.boss.hp).toBe(34);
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
  it("conversion is inert for both sides even with remaining charges", () => {
    for (const side of ["player", "boss"] as const) {
      const s = mana(createBattle(1), ["red"]);
      s.turn = side;
      s[side].mana = [{ id: 100, color: "red", old: false }];
      expect(convert(s, 100, "blue")).toBe(s);
      expect(s[side].conversions).toBe(2);
    }
  });
  it.each([
    ["slash", 6, 0, 0],
    ["heavy", 12, 0, 0],
    ["guard", 0, 6, 0],
    ["intercept", 0, 8, 8],
  ] as const)(
    "%s base and amplified effects",
    (id, damage, barrier, counter) => {
      const index = CARDS.findIndex((c) => c.id === id);
      for (const amplified of [false, true]) {
        let s = mana(createBattle(1), [
          "yellow",
          "yellow",
          "red",
          "red",
          "blue",
          "blue",
        ]);
        if (amplified)
          s = play(
            s,
            CARDS.findIndex((c) => c.id === "amplify"),
          );
        s = play(s, index);
        const bonus = amplified ? 6 : 0;
        expect(s.boss.hp).toBe(40 - (damage > 0 ? damage + bonus : 0));
        expect(s.player.barrier).toBe(barrier > 0 ? barrier + bonus : 0);
        expect(s.player.counter).toBe(counter);
        expect(play(s, index)).toBe(s);
      }
    },
  );
  it("wildcard consumes distinct tokens and prefers carried mana globally", () => {
    for (const colors of [
      ["yellow", "red"],
      ["yellow", "blue"],
      ["yellow", "yellow"],
    ] as Color[][]) {
      let s = mana(createBattle(1), colors);
      s = play(s, 3);
      expect(s.player.amp).toBe(true);
      expect(s.player.mana).toHaveLength(0);
    }
    for (const colors of [["yellow"], ["red", "blue"], []] as Color[][])
      expect(canPlay(mana(createBattle(1), colors), 3)).toBe(false);
    let s = mana(createBattle(1), ["yellow", "red", "yellow", "blue"]);
    s.player.mana[2].old = true;
    s.player.mana[3].old = true;
    s = rawPlay(s, 3, [102, 103]);
    expect(s.player.mana.map((m) => m.id)).toEqual([100, 101]);
    s = endTurn(s, []);
    expect(s.player.amp).toBe(false);
  });
  it("defenses expire and all barriers trigger a capped nonrecursive counter", () => {
    let s = mana(createBattle(1), ["blue", "blue", "blue"]);
    s = play(play(s, 2), 4);
    expect(s.player.barrier).toBe(14);
    s = finishDrawing(endTurn(s, []));
    s = mana(s, ["red", "red", "red"]);
    s.boss.barrier = 2;
    s.boss.counter = 8;
    s = play(s, 0);
    expect(s.player.barrier).toBe(8);
    expect(s.boss.hp).toBe(36);
    expect(s.player.counter).toBe(2);
    expect(s.player.hp).toBe(40);
    s = play(s, 1);
    expect(s.player.barrier).toBe(0);
    expect(s.player.hp).toBe(36);
    expect(s.player.counter).toBe(0);
    expect(s.boss.hp).toBe(34);
    s = endTurn(s, []);
    expect(s.player.counter).toBe(0);
    expect(s.player.barrier).toBe(0);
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
  it("boss prioritizes lethal attacks without converting", () => {
    let s = finishDrawing(endTurn(createBattle(1), []));
    s = mana(s, ["red", "red", "blue"]);
    s.player.hp = 12;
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
    expect(n.player.hp).toBe(40);
    expect(n.boss.hp).toBe(40);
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
        expect(s.boss.conversions).toBe(2);
        expect(s.log.some((l) => l.includes("マナ変換"))).toBe(false);
        expect(s.player.pool.length).toBeLessThanOrEqual(2);
      }
      expect(s.result).not.toBe(null);
    }
  });
});

it("boss live slots keep reservation order and reflect consumption without carry", () => {
  let s = createBattle(2);
  const reserved = bossManaSlots(s)[0];
  expect(bossManaSlots(s).filter(Boolean)).toHaveLength(1);
  s = finishDrawing(endTurn(s, []));
  expect(bossManaSlots(s)[0]).toEqual(reserved);
  expect(bossManaSlots(s).filter(Boolean)).toHaveLength(3);
  s = mana(s, ["red", "red", "blue"]);
  s.boss.mana[2].old = true;
  s = play(s, 1);
  expect(bossManaSlots(s)).toEqual([undefined, undefined, undefined]);
  expect(s.boss.mana).toHaveLength(1);
});

it("amplification is identified by card id when definitions are reordered", () => {
  const cards = CARDS as unknown as (typeof CARDS)[number][];
  const original = [...cards];
  try {
    cards.reverse();
    let s = mana(createBattle(9), ["yellow", "yellow", "red"]);
    s = play(
      s,
      cards.findIndex((c) => c.id === "amplify"),
    );
    s = play(
      s,
      cards.findIndex((c) => c.id === "slash"),
    );
    expect(s.boss.hp).toBe(28);
  } finally {
    cards.splice(0, cards.length, ...original);
  }
});

it("player amplification requires valid distinct explicit IDs and preserves chosen fresh tokens", () => {
  const s = mana(createBattle(1), ["yellow", "yellow", "red", "blue"]);
  s.player.mana[0].old = true;
  expect(rawPlay(s, 3)).toBe(s);
  for (const ids of [
    [],
    [100],
    [100, 100],
    [100, 999],
    [102, 103],
    [100, 101, 102],
  ])
    expect(rawPlay(s, 3, ids)).toBe(s);
  const n = rawPlay(s, 3, [101, 102]);
  expect(n.player.mana.map((m) => m.id)).toEqual([100, 103]);
  expect(n.player.amp).toBe(true);
  expect(rawPlay(n, 3, [100, 103])).toBe(n);
  expect(s.player.used).toEqual([]);
  expect(s.player.amp).toBe(false);
  const old = rawPlay(s, 3, [100, 103]);
  expect(old.player.mana.map((m) => m.id)).toEqual([101, 102]);
  expect(rawPlay(s, 3, [100, 101]).player.amp).toBe(true);
});
it("boss amplification retains automatic payment", () => {
  let s = finishDrawing(endTurn(createBattle(1), []));
  s = mana(s, ["yellow", "yellow", "red"]);
  const n = rawPlay(s, 3);
  expect(n.boss.amp).toBe(true);
  expect(n.boss.mana).toHaveLength(1);
});


describe("マナ袋の不足分補充とボス先行抽選", () => {
  it.each([1, 2])("残数%d個を使い切り、3個になるまで補充袋から引く", (remaining) => {
    let state = createBattle(23);
    state.player.bag = Array<Color>(remaining).fill("blue");
    state = cycle(state);
    expect(state.player.drawn).toHaveLength(3);
    expect(state.player.drawn.slice(0, remaining).every((m) => m.color === "blue")).toBe(true);
    expect(state.player.bag).toHaveLength(9 - (3 - remaining));
    expect(new Set(state.player.drawn.map((m) => m.id)).size).toBe(3);
  });

  it("ボスの先行確定1個を保持し、残り2個の抽選途中で補充する", () => {
    const state = createBattle(17);
    const reserved = state.boss.drawn[0];
    state.boss.bag = ["blue"];
    const bossTurn = endTurn(state, []);
    expect(bossTurn.boss.drawn).toHaveLength(3);
    expect(bossTurn.boss.drawn[0]).toEqual(reserved);
    expect(bossTurn.boss.drawn[1].color).toBe("blue");
    expect(bossTurn.boss.bag).toHaveLength(8);
    expect(new Set(bossTurn.boss.drawn.map((m) => m.id)).size).toBe(3);
  });
});



describe("STEP 1：双方共通の斬撃6", () => {
  it.each(["player", "boss"] as const)("%sの斬撃は赤1を消費し、同じターンに再使用できない", (side) => {
    let state = createBattle(31);
    if (side === "boss") state = finishDrawing(endTurn(state, []));
    state = mana(state, ["red", "red"]);
    const index = CARDS.findIndex((card) => card.id === "slash");
    const target = side === "player" ? "boss" : "player";
    const next = rawPlay(state, index);
    expect(next[target].hp).toBe(34);
    expect(next[side].mana).toHaveLength(1);
    expect(next[side].used).toEqual([index]);
    expect(canPlay(next, index)).toBe(false);
    expect(rawPlay(next, index)).toBe(next);
    expect(canPlay(mana(state, ["blue"]), index)).toBe(false);
  });

  it.each([[0, 34, 0], [3, 37, 0], [6, 40, 0], [8, 40, 2]])(
    "バリア%dに対して斬撃6を解決する", (barrier, hp, remaining) => {
      const state = mana(createBattle(31), ["red"]);
      state.boss.barrier = barrier;
      const next = rawPlay(state, CARDS.findIndex((card) => card.id === "slash"));
      expect(next.boss.hp).toBe(hp);
      expect(next.boss.barrier).toBe(remaining);
    },
  );
});

describe("STEP 2：増幅の固定加算", () => {
  it.each(["player", "boss"] as const)("%sの増幅は次の正の効果だけに＋6し、反撃上限を増やさない", (side) => {
    for (const [id, hp, barrier, counter] of [
      ["slash", 28, 0, 0], ["heavy", 22, 0, 0],
      ["guard", 40, 12, 0], ["intercept", 40, 14, 8],
    ] as const) {
      let state = createBattle(9);
      if (side === "boss") state = finishDrawing(endTurn(state, []));
      // 3新規＋2持ち越しの最大5個でコンボを成立させる。
      state = mana(state, ["yellow", "yellow", "red", "blue", id === "heavy" ? "red" : "blue"]);
      state[side].mana[0].old = true; state[side].mana[1].old = true;
      const amp = CARDS.findIndex(card => card.id === "amplify");
      const target = side === "player" ? "boss" : "player";
      state = rawPlay(state, amp, [100,101]);
      expect(state[target].hp).toBe(40); expect(state[side].barrier).toBe(0);
      expect(state[side].amp).toBe(true);
      expect(rawPlay(state, amp, [102,103])).toBe(state);
      const next = rawPlay(state, CARDS.findIndex(card => card.id === id));
      expect(next[target].hp).toBe(hp); expect(next[side].barrier).toBe(barrier);
      expect(next[side].counter).toBe(counter); expect(next[side].amp).toBe(false);
    }
  });

  it("強化迎撃の反撃は累計8までで、次カードには増幅が残らない", () => {
    let state = mana(createBattle(7), ["yellow", "yellow", "blue", "blue", "blue"]);
    state = rawPlay(state, 3, [100,101]); state = rawPlay(state, 4);
    state = rawPlay(state, 2); expect(state.player.barrier).toBe(20);
    expect(state.player.counter).toBe(8);
    state = mana(finishDrawing(endTurn(state, [])), ["red", "red", "red"]);
    state = rawPlay(state, 0); expect(state.boss.hp).toBe(34);
    state = rawPlay(state, 1); expect(state.boss.hp).toBe(32);
    expect(state.player.counter).toBe(0); expect(state.player.hp).toBe(40);
  });

  it("増幅待機は未使用ならターン終了で消える", () => {
    let state = mana(createBattle(7), ["yellow", "red"]);
    state = rawPlay(state, 3, [100,101]);
    expect(state.player.amp).toBe(true);
    state = endTurn(state, []); expect(state.player.amp).toBe(false);
  });

  it("ボスAIは固定加算の増幅重撃18で合法的に決着する", () => {
    let state = mana(finishDrawing(endTurn(createBattle(7), [])), ["yellow", "yellow", "red", "red"]);
    state.boss.mana[0].old = true; state.player.hp = 18;
    state = bossStep(state); expect(state.boss.amp).toBe(true);
    expect(state.boss.mana).toHaveLength(2);
    state = bossStep(state); expect(state.result).toBe("boss");
    expect(state.boss.used).toEqual([3,1]); expect(state.boss.mana).toHaveLength(0);
  });
});
