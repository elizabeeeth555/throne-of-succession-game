import { COLORS } from "./rules";
import { canPlay, deckOf } from "./engine";
import { legalPayments } from "./mana";
import type { Battle, EffectChoice } from "./types";

export interface CardAction {
  cardIndex: number;
  manaIds: number[];
  options?: EffectChoice;
}

// カードの意味・名前を判断せず、コストと使用可能状態から操作データを生成する。
export function* legalCardActions(state: Battle): Generator<CardAction> {
  for (let cardIndex = 0; cardIndex < deckOf(state).length; cardIndex++) {
    if (!canPlay(state, cardIndex)) continue;
    for (const manaIds of legalPayments(
      state[state.turn].mana,
      deckOf(state)[cardIndex].cost,
    )) {
      const actor = state[state.turn],
        card = deckOf(state)[cardIndex];
      const choices: EffectChoice[] = [];
      if (card.id === "tune") {
        for (const token of actor.mana.filter((m) => !manaIds.includes(m.id)))
          for (const color of COLORS.filter((c) => c !== token.color))
            choices.push({ targetId: token.id, color });
      } else if (
        card.id === "deprive" &&
        state[state.turn === "boss" ? "player" : "boss"].pool.length
      ) {
        for (const token of state[state.turn === "boss" ? "player" : "boss"]
          .pool)
          choices.push({ targetId: token.id });
      } else choices.push({});
      const reds = actor.mana.filter(
        (m) => manaIds.includes(m.id) && m.color === "red",
      );
      for (const options of choices) {
        if (actor.ignition && reds.length > 1)
          for (const red of reds)
            yield {
              cardIndex,
              manaIds,
              options: { ...options, returnId: red.id },
            };
        else
          yield {
            cardIndex,
            manaIds,
            ...(Object.keys(options).length ? { options } : {}),
          };
      }
    }
  }
}
