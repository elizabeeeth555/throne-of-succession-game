import { bossStep, convert, endTurn, play, type Battle, type Color } from "../battle";

// 表示やAI内部の探索ではなく、実際に採用する戦闘操作だけをこの関数に渡す。
// 計測保存や通信の副作用は置かず、既存の戦闘ルールをそのまま利用する。
export type BattleAction =
  | { type: "play-card"; cardIndex: number; selectedMana?: readonly number[] }
  | { type: "end-turn"; manaIds: number[] }
  | { type: "convert-mana"; manaId: number; color: Color }
  | { type: "boss-step" };

export function applyBattleAction(state: Battle, action: BattleAction): Battle {
  switch (action.type) {
    case "play-card":
      return play(state, action.cardIndex, action.selectedMana);
    case "end-turn":
      return endTurn(state, action.manaIds);
    case "convert-mana":
      return convert(state, action.manaId, action.color);
    case "boss-step":
      return bossStep(state);
  }
}
