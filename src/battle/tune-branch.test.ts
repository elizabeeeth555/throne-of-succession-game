import { describe, expect, it } from "vitest";
import {
  canPlay,
  createBattle,
  deckOf,
  endTurn,
  finishDrawing,
  play,
} from "./engine";
import { draw } from "./mana";
import { styleDeck } from "./rules";
import { bossStep, searchBossAction, AI_SEARCH_LIMITS } from "./bossAI";
import { initialBag, type BagChoice } from "../run";
import { BattleController } from "../telemetry/recorder";
import { validateRecord } from "../telemetry/validation";
import type { Battle, Color, EffectChoice, Side } from "./types";

function setup(side: Side = "player") {
  let s = createBattle(123, {
    player: {
      name: "英雄",
      deck: styleDeck("技"),
      initialBag: initialBag("技", "balanced"),
    },
    boss: {
      name: "王",
      deck: styleDeck("技"),
      initialBag: initialBag("技", "specialized"),
    },
  });
  // ボス側の記録も、予告1個→残り2個→actingの正規境界から検証する。
  if (side === "boss") s = finishDrawing(endTurn(s, []));
  s[side].mana = [
    { id: 100, color: "yellow", old: false },
    { id: 101, color: "blue", old: false },
  ];
  return s;
}
const index = (s: Battle, id: string) =>
  deckOf(s).findIndex((c) => c.id === id);
const tune = (s: Battle) =>
  play(s, index(s, "tune"), [100], { targetId: 101, color: "red" });

describe.each(["player", "boss"] as Side[])("%sの調律・分岐術", (side) => {
  it("合法な確定でだけ別マナを変色し、非復元で1個抽選する（増幅でも抽選数不変）", () => {
    const s = setup(side);
    s[side].amp = true;
    const before = structuredClone(s);
    const expected = structuredClone(s);
    const drawn = draw(expected, side, 1);
    const n = tune(s);
    expect(s).toEqual(before);
    expect(n[side].mana).toEqual([
      { id: 101, color: "red", old: false },
      ...drawn,
    ]);
    expect(n[side].drawn).toEqual([...s[side].drawn, ...drawn]);
    expect(n[side].bag).toEqual(expected[side].bag);
    expect(n.seed).toBe(expected.seed);
    expect(n.nextId).toBe(s.nextId + 1);
    expect(n[side].used).toEqual([index(s, "tune")]);
    expect(n[side].barrier).toBe(0);
    expect(n.player.hp).toBe(40);
    expect(n.boss.hp).toBe(40);
    expect(n[side].amp).toBe(false);
    expect(n.lastAction).toMatchObject({
      paid: [s[side].mana[0]],
      drawn,
      options: { targetId: 101, color: "red" },
    });
    const attacked = play(n, index(n, "slash"), [101]);
    expect(attacked[side === "player" ? "boss" : "player"].hp).toBe(34);
    // 使用済みなら新しく黄が増えても再使用できず、袋も進まない。
    expect(tune(n)).toBe(n);
  });
  it.each(["balanced", "specialized"] as BagChoice[])(
    "空袋を自身の%s初期袋で補充する",
    (choice) => {
      const s = setup(side);
      s[side].initialBag = initialBag("技", choice);
      s[side].bag = [];
      const n = tune(s);
      const drawn = n.lastAction!.drawn[0];
      expect([...n[side].bag, drawn.color].sort()).toEqual(
        [...s[side].initialBag].sort(),
      );
      expect(n[side].bag).toHaveLength(8);
      expect(drawn).toMatchObject({ id: s.nextId, old: false });
      s[side].bag = ["blue"];
      const last = tune(s);
      expect(last[side].bag).toEqual([]);
      expect(last.lastAction!.drawn).toEqual([
        { id: s.nextId, color: "blue", old: false },
      ]);
    },
  );
  it.each([false, true])(
    "変色マナの保存資格 old=%s と追加マナの保存・失効を守る",
    (old) => {
      const s = setup(side);
      s[side].mana[1].old = old;
      const n = tune(s);
      const extra = n.lastAction!.drawn[0];
      expect(n[side].mana.find((m) => m.id === 101)).toEqual({
        id: 101,
        color: "red",
        old,
      });
      if (old) expect(endTurn(n, [101])).toBe(n);
      const ids = old ? [extra.id] : [101, extra.id];
      let next = endTurn(n, ids);
      expect(next[side].pool.map((m) => m.id)).toEqual(ids);
      // 次の自ターンでoldになり、再保存できない。
      next = endTurn(finishDrawing(next), []);
      next = finishDrawing(next);
      expect(next.turn).toBe(side);
      for (const id of ids) {
        expect(next[side].mana.find((m) => m.id === id)?.old).toBe(true);
        expect(endTurn(next, [id])).toBe(next);
      }
      const expired = endTurn(next, []);
      expect(expired[side].pool).toEqual([]);
      expect(expired[side].mana).toEqual([]);
    },
  );
  it.each([false, true])(
    "黄黄分岐は4/4、増幅時10/10、抽選は常に1個 amp=%s",
    (amp) => {
      const s = setup(side);
      s[side].mana[1].color = "yellow";
      s[side].amp = amp;
      const n = play(s, index(s, "branch"), [101, 100]);
      expect(n[side].barrier).toBe(amp ? 10 : 4);
      expect(n[side === "player" ? "boss" : "player"].hp).toBe(
        40 - (amp ? 10 : 4),
      );
      expect(n.lastAction!.drawn).toHaveLength(1);
      expect(n[side].bag).toHaveLength(s[side].bag.length - 1);
      expect(n[side].mana).toEqual(n.lastAction!.drawn);
      expect(endTurn(n, [n[side].mana[0].id])).not.toBe(n);
    },
  );
});

it("未確定・不正な対象、色、支払いでは乱数・袋・使用状態を一切進めない", () => {
  const s = setup();
  const before = structuredClone(s);
  const choices: EffectChoice[] = [
    {},
    { targetId: 100, color: "red" },
    { targetId: 999, color: "red" },
    { targetId: 101, color: "blue" },
    { targetId: 101 },
    { targetId: 101, color: "invalid" as Color },
  ];
  for (const options of choices)
    expect(play(s, index(s, "tune"), [100], options)).toBe(s);
  for (const ids of [[], [100, 100], [999], [101]])
    expect(
      play(s, index(s, "tune"), ids, { targetId: 101, color: "red" }),
    ).toBe(s);
  expect(s).toEqual(before);
  s.player.mana = [s.player.mana[0]];
  expect(canPlay(s, index(s, "tune"))).toBe(false);
  expect(tune(s)).toBe(s);
});

it("旧tuned印は効果を増やさず、調律後の斬撃も増幅だけを加算する", () => {
  let s = setup();
  s.player.mana[1].tuned = true;
  s = tune(s);
  expect(s.player.mana.some((m) => m.tuned)).toBe(false);
  s.player.amp = true;
  s.player.mana.find((m) => m.id === 101)!.tuned = true;
  const n = play(s, index(s, "slash"), [101]);
  expect(n.boss.hp).toBe(28);
});

it("調律の変色後の既知マナで斬撃を探索し、実行は同じ選択と1抽選を使う", () => {
  const s = setup("boss");
  s.player.hp = 6;
  const snapshot = structuredClone(s);
  const r = searchBossAction(s);
  expect(r.action).toEqual({
    cardIndex: index(s, "tune"),
    manaIds: [100],
    options: { targetId: 101, color: "red" },
  });
  expect(r.score).toBe(Infinity);
  expect(r.transitions).toBeLessThanOrEqual(AI_SEARCH_LIMITS.maxTransitions);
  for (const seed of [1, 555, 99999])
    expect(searchBossAction({ ...s, seed }).action).toEqual(r.action);
  expect(s).toEqual(snapshot);
  const next = bossStep(s);
  expect(next).toEqual(tune(s));
  expect(next.lastAction!.drawn).toHaveLength(1);
  const won = bossStep(next);
  expect(won.result).toBe("boss");
});

it("未知の追加抽選だけで成立する勝利をAI探索で先読みしない", () => {
  const s = setup("boss");
  s.boss.mana[1].color = "yellow";
  s.boss.initialBag = ["red"];
  s.boss.bag = ["red"];
  s.boss.used = [index(s, "tune")];
  s.player.hp = 10;
  const r = searchBossAction(s);
  expect(r.action?.cardIndex).toBe(index(s, "branch"));
  expect(r.score).toBeLessThan(Infinity);
  const next = bossStep(s);
  expect(next.lastAction!.drawn[0].color).toBe("red");
  expect(bossStep(next).result).toBe("boss");
});

it.each(["player", "boss"] as Side[])(
  "%sの確定した調律だけをログ化し、旧印付きv1ログと新ログを同じ形式で読める",
  (side) => {
    const s = setup(side);
    let id = 0;
    const saved: import("../telemetry/events").BattleRecord[] = [];
    const controller = new BattleController(s, 123, {
      id: () => `log-${++id}`,
      now: () => 100000,
      sessionId: "test",
      buildId: "test",
      save: (r) => saved.push(structuredClone(r)),
      notify() {},
    });
    controller.dispatch({
      type: "play-card",
      cardIndex: index(s, "tune"),
      selectedMana: [100],
    });
    searchBossAction({ ...s, turn: "boss" });
    expect(saved).toHaveLength(1);
    const action = {
      type: "play-card" as const,
      cardIndex: index(s, "tune"),
      selectedMana: [100],
      options: { targetId: 101, color: "red" as const },
    };
    const after = controller.dispatch(action);
    expect(after).toEqual(tune(s));
    expect(saved).toHaveLength(2);
    const record = JSON.parse(JSON.stringify(saved.at(-1)));
    expect(validateRecord(record)).toEqual([]);
    const card = saved.at(-1)!.events.at(-1)!;
    if (card.event_type !== "card_played") throw Error("card event missing");
    expect(card.payload.consumed.map((m) => m.id)).toEqual([100]);
    expect(card.payload.effects).toEqual(after.lastAction);
    expect(card.payload.effects!.drawn).toHaveLength(1);
    expect(card.payload.effects!.options).toEqual(action.options);
    // 保存した支払いと対象・色を再適用すれば乱数・袋・結果まで一致する。
    expect(
      play(
        s,
        index(s, card.payload.card_id),
        card.payload.consumed.map((m) => m.id),
        card.payload.effects!.options,
      ),
    ).toEqual(after);
    // 旧ログのsnapshot・印は削除・再解釈せず、そのまま検証・JSON往復できる。
    const legacy = structuredClone(saved.at(-1)!);
    const oldEvent = legacy.events.at(-1)!;
    if (oldEvent.event_type !== "card_played")
      throw Error("card event missing");
    oldEvent.payload.mana_before[1].tuned = true;
    oldEvent.payload.effects!.drawn = [];
    expect(validateRecord(JSON.parse(JSON.stringify(legacy)))).toEqual([]);
  },
);

it.each(["red", "blue"] as Color[])(
  "分岐術の%s分岐は基礎9、追加抽選なしを維持する",
  (color) => {
    const s = setup();
    s.player.mana[1].color = color;
    const n = play(s, index(s, "branch"), [100, 101]);
    expect(n.boss.hp).toBe(color === "red" ? 31 : 40);
    expect(n.player.barrier).toBe(color === "blue" ? 9 : 0);
    expect(n.lastAction!.drawn).toEqual([]);
    expect(n.seed).toBe(s.seed);
    expect(n.player.bag).toEqual(s.player.bag);
  },
);

it("調律で追加したマナは即使用でき、追加抽選後も保存上限は2のまま", () => {
  const s = setup();
  s.player.bag = ["blue"];
  s.player.mana.push({ id: 102, color: "yellow", old: false });
  const n = tune(s);
  const drawn = n.lastAction!.drawn[0];
  expect(play(n, index(n, "guard"), [drawn.id]).player.barrier).toBe(6);
  expect(
    endTurn(
      n,
      n.player.mana.map((m) => m.id),
    ),
  ).toBe(n);
  expect(endTurn(n, [101, drawn.id]).player.pool).toHaveLength(2);
});
