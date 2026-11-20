import { CARDS, RULES, canPlay, type Battle, type Side } from "../battle";
import { MANA_NAMES } from "./ManaOrb";

const cardDisplayOrder = ["slash", "heavy", "guard", "intercept", "amplify"];
// 画面表示の順序だけ変更する。元のカード配列と戦闘中のインデックスを維持する。
const displayedCards = CARDS.map((card, index) => ({ card, index })).sort(
  (a, b) =>
    cardDisplayOrder.indexOf(a.card.id) - cardDisplayOrder.indexOf(b.card.id),
);

function cardEffect(card: (typeof CARDS)[number]): string {
  if (card.id === "amplify")
    return `次カードのダメージ・バリア＋${RULES.amplification}`;
  if (card.damage) return `${card.damage} ダメージ`;
  return `バリア ${card.barrier}`;
}

type Props = {
  state: Battle;
  side: Side;
  active: boolean;
  dialogOpen: boolean;
  onInspect: (index: number, anchor: HTMLButtonElement) => void;
};

export function CardHand({
  state,
  side,
  active,
  dialogOpen,
  onInspect,
}: Props) {
  const fighter = state[side];
  return (
    <div className="deck">
      <small>固定手札 / 各ターン1回</small>
      <div className="cards">
        {displayedCards.map(({ card, index }) => (
          <button
            key={card.id}
            className={[
              "card",
              card.id,
              fighter.used.includes(index) ? "used" : "",
              side === "boss" || !active || !canPlay(state, index)
                ? "unavailable"
                : "",
            ]
              .filter(Boolean)
              .join(" ")}
            aria-haspopup="dialog"
            onClick={(event) => {
              if (!dialogOpen) onInspect(index, event.currentTarget);
            }}
          >
            <b>{card.name}</b>
            <strong>{card.icon}</strong>
            <span>{card.cost.map((cost) => MANA_NAMES[cost]).join("＋")}</span>
            <small>
              {cardEffect(card)}
              {card.counter ? " / 反撃 " + card.counter : ""}
            </small>
            {fighter.used.includes(index) && <em>使用済</em>}
          </button>
        ))}
      </div>
    </div>
  );
}
