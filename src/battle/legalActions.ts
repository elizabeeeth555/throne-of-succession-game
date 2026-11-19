import { CARDS } from "./rules";
import { canPlay } from "./engine";
import { legalPayments } from "./mana";
import type { Battle } from "./types";

export interface CardAction {
  cardIndex: number;
  manaIds: number[];
}

// カードの意味・名前を判断せず、コストと使用可能状態から操作データを生成する。
export function* legalCardActions(state: Battle): Generator<CardAction> {
  for (let cardIndex = 0; cardIndex < CARDS.length; cardIndex++) {
    if (!canPlay(state, cardIndex)) continue;
    for (const manaIds of legalPayments(
      state[state.turn].mana,
      CARDS[cardIndex].cost,
    )) {
      yield { cardIndex, manaIds };
    }
  }
}
