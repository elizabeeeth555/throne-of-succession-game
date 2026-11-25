import { BUILDING_CARDS, CARD_STYLES } from "./battle/buildingRules";
import type { Run } from "./run";
import type { Card, Style } from "./battle/rules";

export function validDeck(deck: readonly Card[]) {
  return deck.length === 5 && new Set(deck.map((c) => c.id)).size === 5;
}
// 抽選は機会を作る時だけ行う。画面の選択・キャンセル・再描画はこの関数を呼ばない。
export function offerCards(run: Run): Run {
  if (run.offered) return run;
  if (!run.champion?.style || !validDeck(run.champion.deck)) return run;
  const available = BUILDING_CARDS.filter(
    (c) => !run.champion!.deck.some((d) => d.id === c.id),
  );
  const guaranteed = available.filter((c) =>
    CARD_STYLES[run.champion!.style as Style].includes(c.id),
  );
  let seed = run.seed;
  const pick = (cards: readonly Card[]) => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return cards[Math.floor((seed / 4294967296) * cards.length)];
  };
  const offered: string[] = [];
  if (guaranteed.length) offered.push(pick(guaranteed).id);
  while (offered.length < 3 && offered.length < available.length)
    offered.push(pick(available.filter((c) => !offered.includes(c.id))).id);
  return { ...run, seed, offered };
}
function advance(run: Run): Run {
  const exchangesLeft = run.exchangesLeft! - 1;
  const next: Run = {
    ...run,
    exchangesLeft,
    offered: undefined,
    phase: exchangesLeft ? "exchange" : "battle",
  };
  return exchangesLeft ? offerCards(next) : next;
}
export function exchangeCard(
  run: Run,
  incoming: string,
  outgoing: string,
): Run {
  if (
    run.phase !== "exchange" ||
    !run.exchangesLeft ||
    !run.champion ||
    !validDeck(run.champion.deck) ||
    !run.offered?.includes(incoming)
  )
    return run;
  const card = BUILDING_CARDS.find((c) => c.id === incoming);
  if (
    !card ||
    run.champion.deck.some((c) => c.id === incoming) ||
    !run.champion.deck.some((c) => c.id === outgoing)
  )
    return run;
  const deck = run.champion.deck.map((c) => (c.id === outgoing ? card : c));
  return advance({ ...run, champion: { ...run.champion, deck } });
}
export function skipExchange(run: Run): Run {
  return run.phase === "exchange" &&
    run.exchangesLeft &&
    run.champion &&
    validDeck(run.champion.deck)
    ? advance(run)
    : run;
}
