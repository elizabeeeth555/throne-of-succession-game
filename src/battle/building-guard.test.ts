import { describe, expect, it } from "vitest";
import { buildingDeck } from "./buildingRules";
import { AI_SEARCH_LIMITS, bossStep, searchBossAction } from "./bossAI";
import { createBattle, deckOf, endTurn, finishDrawing, play } from "./engine";
import { CARDS, styleDeck } from "./rules";
import { initialBag } from "../run";
import { transitionEvents } from "../telemetry/events";
import type { Battle, Color, Side } from "./types";

const opposite = (side: Side): Side => side === "player" ? "boss" : "player";
const index = (s: Battle, id: string) => deckOf(s).findIndex((c) => c.id === id);
const pass = (s: Battle) => finishDrawing(endTurn(s, []));
function guardBattle() {
  const guard = { name: "護", deck: buildingDeck("護"), initialBag: initialBag("護", "balanced"), building: true };
  return createBattle(51, { player: guard, boss: guard });
}

describe.each(["player", "boss"] as const)("%sの盾打と防御状態", (side) => {
  it("敵バリアで通常どおり軽減し、ログ・計測にもバリア非消費と同じ結果を残す", () => {
    let s = guardBattle();
    if (side === "boss") s = pass(s);
    s[side].mana = [{ id: 100, color: "red", old: false }];
    s[side].barrier = 4;
    s[opposite(side)].barrier = 2;
    const n = play(s, index(s, "shieldStrike"), [100]);
    expect(n[side].barrier).toBe(4);
    expect(n[opposite(side)]).toMatchObject({ barrier: 0, hp: 37 });
    expect(n.log.some((line) => line.includes("盾打"))).toBe(true);
    const events = transitionEvents(s, n, 100);
    expect(events).toHaveLength(1);
    expect(events[0].event_type).toBe("card_played");
    if (events[0].event_type !== "card_played") throw Error("missing card event");
    expect(events[0].payload).toMatchObject({
      card_id: "shieldStrike",
      consumed: [{ id: 100, color: "red", old: false }],
      changes: {
        [side]: { before: { barrier: 4 }, after: { barrier: 4 } },
        [opposite(side)]: { before: { hp: 40, barrier: 2 }, after: { hp: 37, barrier: 0 } },
      },
    });
  });
  it("盾打はバリア・迎撃・展延を維持し、残ったバリアだけを次の自ターンに持ち越す", () => {
    let s = guardBattle();
    if (side === "boss") s = pass(s);
    s[side].mana = (["blue", "blue", "yellow", "red"] as Color[]).map((color, i) => ({ id: 100 + i, color, old: false }));
    s = play(s, index(s, "intercept"), [100, 101]);
    s = play(s, index(s, "barrierExtension"), [102]);
    expect(s[side]).toMatchObject({ barrier: 8, counter: 8, counterIgnoresBarrier: true, barrierCarry: true });
    const before = structuredClone(s);
    s = play(s, index(s, "shieldStrike"), [103]);
    expect(s[side]).toMatchObject({ barrier: 8, counter: 8, counterIgnoresBarrier: true, barrierCarry: true });
    expect(s[opposite(side)].hp).toBe(33);
    expect(s[side].mana).toEqual([]);
    expect(play(s, index(s, "shieldStrike"), [103])).toBe(s);
    expect(before[side].used).not.toContain(index(s, "shieldStrike"));

    s = pass(s);
    s[s.turn].mana = [{ id: 200, color: "red", old: false }];
    s = play(s, index(s, "slash"), [200]);
    expect(s[side]).toMatchObject({ hp: 40, barrier: 3, counter: 3, barrierCarry: true });
    expect(s[opposite(side)].hp).toBe(28);
    s = pass(s);
    expect(s.turn).toBe(side);
    expect(s[side]).toMatchObject({ barrier: 3, counter: 0, barrierCarry: false });
    // 再度展延しなければ、持ち越したバリアも次の自ターンには失効する。
    s = pass(pass(s));
    expect(s[side].barrier).toBe(0);
  });
});

function counterFixture(inherited: boolean, colors: Color[]) {
  const s = pass(guardBattle());
  if (!inherited) {
    s.boss.deck = structuredClone(CARDS);
    s.boss.building = undefined;
  }
  s.boss.mana = colors.map((color, i) => ({ id: 100 + i, color, old: false }));
  Object.assign(s.player, { barrier: 19, counter: 8, counterIgnoresBarrier: true });
  return s;
}

// ターン終了時のバリア自動リセットを攻撃成果に数えず、カード解決時点を確認する。
function playBossTurn(initial: Battle) {
  let s = initial;
  const attacks: Battle[] = [];
  for (let step = 0; step < 6 && s.turn === "boss" && !s.result; step++) {
    const before = s;
    s = bossStep(s);
    expect(s).not.toBe(before);
    if (s.boss.used.length > before.boss.used.length &&
      (s.player.hp < before.player.hp || s.player.barrier < before.player.barrier)) attacks.push(s);
  }
  expect(s.turn !== "boss" || !!s.result).toBe(true);
  return { state: s, attacks };
}

describe.each([false, true])("構築PoCのボス（継承=%s）", (inherited) => {
  it.each([
    { colors: ["red"] },
    { colors: ["red", "blue", "yellow"] },
  ] as { colors: Color[] }[])("$colorsから非致死反撃を受け入れ、バリアだけでも削る", ({ colors }) => {
    const s = counterFixture(inherited, colors);
    const before = structuredClone(s);
    const r = searchBossAction(s);
    expect(r.action).toBeDefined();
    expect(r.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
    expect(searchBossAction(before)).toEqual(r);
    const result = playBossTurn(s);
    expect(result.attacks.length).toBeGreaterThan(0);
    expect(result.attacks.some((n) => n.player.hp === 40 && n.player.barrier < 19 && n.boss.hp < 40)).toBe(true);
    expect(result.state.result).not.toBe("player");
    expect(s).toEqual(before);
  });
  it("反撃で確実に敗北する場合は攻撃を避け、合法にターンを終了できる", () => {
    const s = counterFixture(inherited, ["red"]);
    s.boss.hp = 1;
    expect(searchBossAction(s).action).toBeUndefined();
    const { state, attacks } = playBossTurn(s);
    expect(attacks).toEqual([]);
    expect(state.boss.hp).toBe(1);
    expect(state.boss.pool).toEqual([{ id: 100, color: "red", old: false }]);
  });
});

it("交換なしのM1・M2固定試遊では通常バリアへの反撃回避判断を維持する", () => {
  for (const deck of [CARDS, styleDeck("護")]) {
    const config = { name: "固定", deck, initialBag: initialBag("護", "balanced") };
    const s = pass(createBattle(51, { player: config, boss: config }));
    s.boss.mana = [{ id: 100, color: "red", old: false }];
    Object.assign(s.player, { barrier: 19, counter: 8, counterIgnoresBarrier: true });
    expect(searchBossAction(s).action).toBeUndefined();
    expect(bossStep(s).turn).toBe("player");
  }
});

it("攻撃優先はカードIDに依存せず、未知IDの合法な攻撃にも適用する", () => {
  const s = counterFixture(true, ["red"]);
  s.boss.deck = s.boss.deck!.map((c) => c.id === "slash" ? { ...c, id: "test-generic-attack", damage: 7 } : c);
  const r = searchBossAction(s);
  expect(r.action?.cardIndex).toBe(0);
  const n = bossStep(s);
  expect(n.player.barrier).toBe(12);
  expect(n.boss.hp).toBe(33);
});
