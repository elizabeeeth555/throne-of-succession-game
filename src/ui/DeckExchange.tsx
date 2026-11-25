import { useState } from "react";
import { BUILDING_CARDS } from "../battle/buildingRules";
import type { Run } from "../run";
import { effectDescription } from "./CardDetail";
import { MANA_NAMES } from "./ManaOrb";
import type { Card } from "../battle/rules";

export function DeckExchange({
  run,
  onExchange,
  onSkip,
}: {
  run: Run;
  onExchange: (incoming: string, outgoing: string) => void;
  onSkip: () => void;
}) {
  const [incoming, setIncoming] = useState<string>();
  const [outgoing, setOutgoing] = useState<string>();
  const show = (card: Card, selected: boolean, choose: () => void) => (
    <article className={`card ${card.cost[0]}`} key={card.id}>
      <button aria-pressed={selected} onClick={choose}>
        {card.name} {card.cost.map((c) => MANA_NAMES[c]).join("＋")}
      </button>
      <p>{effectDescription(card)}</p>
    </article>
  );
  return (
    <main className="top-screen deck-exchange">
      <h1>カード交換・残り{run.exchangesLeft}回</h1>
      <h2>現在の5枚（交換元を選択）</h2>
      <section className="cards">
        {run.champion!.deck.map((c) =>
          show(c, outgoing === c.id, () => setOutgoing(c.id)),
        )}
      </section>
      <h2>候補（1枚選択）</h2>
      <section className="cards">
        {run
          .offered!.map((id) => BUILDING_CARDS.find((c) => c.id === id)!)
          .map((c) => show(c, incoming === c.id, () => setIncoming(c.id)))}
      </section>
      <div className="exchange-actions">
        <button
          onClick={() => {
            setIncoming(undefined);
            setOutgoing(undefined);
          }}
        >
          選択をキャンセル
        </button>
        <button onClick={onSkip}>見送る</button>
        <button
          disabled={!incoming || !outgoing}
          onClick={() => onExchange(incoming!, outgoing!)}
        >
          交換を確定
        </button>
      </div>
    </main>
  );
}
