import { bossStep, convert, endTurn, play, type Battle, type Color } from "../battle";

// 表示やAI内部の探索ではなく、実際に採用する戦闘操作だけをこの関数に渡す。
// Reactが同じ更新を再評価しても安全な純粋関数とする。計測・保存・通信はここで行わない。
export type BattleAction =
  | { type: "play-card"; cardIndex: number; selectedMana?: readonly number[]; options?: import("../battle/types").EffectChoice }
  | { type: "end-turn"; manaIds: number[] }
  | { type: "convert-mana"; manaId: number; color: Color }
  | { type: "boss-step" };

export function applyBattleAction(state: Battle, action: BattleAction): Battle {
  switch (action.type) {
    case "play-card":
      return play(state, action.cardIndex, action.selectedMana, action.options);
    case "end-turn":
      return endTurn(state, action.manaIds);
    case "convert-mana":
      return convert(state, action.manaId, action.color);
    case "boss-step":
      return bossStep(state);
  }
}
