import { describe, expect, it } from "vitest";
import { createBattle, endTurn, play, type Battle } from "../battle";
import { applyBattleAction } from "./applyBattleAction";

describe("確定した戦闘操作の実行境界", () => {
  it("カード使用は既存の戦闘コアと同じ結果を返し、入力を変更しない", () => {
    const state = createBattle(11);
    state.player.mana = [{ id: 100, color: "red", old: false }];
    const expected = play(state, 0);
    const next = applyBattleAction(state, { type: "play-card", cardIndex: 0 });
    expect(next).toEqual(expected);
    expect(next.boss.hp).toBe(36);
    expect(state.boss.hp).toBe(40);
  });

  it("無効な操作は状態を変更しない", () => {
    const state = createBattle(11);
    expect(applyBattleAction(state, { type: "play-card", cardIndex: 99 })).toBe(state);
    expect(applyBattleAction(state, { type: "convert-mana", manaId: -1, color: "blue" })).toBe(state);
  });

  it("ターン終了とボスの進行は同じ戦闘状態遷移を使う", () => {
    const state = createBattle(21);
    const ended = applyBattleAction(state, { type: "end-turn", manaIds: [] });
    expect(ended).toEqual(endTurn(state, []));
    const next = applyBattleAction(ended, { type: "boss-step" });
    expect(next.phase).toBe("acting");
    expect(next.turn).toBe("boss");
    expect(ended.phase).toBe("drawing");
  });
});
