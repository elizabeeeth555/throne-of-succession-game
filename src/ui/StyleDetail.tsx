import { buildingDeck } from "../battle/buildingRules";
import { useState } from "react";
import { styleDeck, type Style } from "../battle/rules";
import { BAG_CHOICES, bagCounts, type BagChoice } from "../run";
import { effectDescription } from "./CardDetail";
import { MANA_NAMES } from "./ManaOrb";

export function StyleDetail({
  style,
  building = false,
  hero,
  canConfirm,
  onConfirm,
  onBack,
}: {
  style: Style;
  building?: boolean;
  hero: string;
  canConfirm: boolean;
  onConfirm: (choice: BagChoice) => void;
  onBack: () => void;
}) {
  const [choice, setChoice] = useState<BagChoice>("balanced");
  return (
    <main className="top-screen style-detail">
      <h1>
        英雄 {hero} ／ {style}の流派
      </h1>
      <section className="cards style-deck" aria-label="初期カード5枚">
        {(building ? buildingDeck(style) : styleDeck(style)).map((card) => (
          <article key={card.id} className={`card ${card.id} ${card.cost[0]}`}>
            <h2>{card.name}</h2>
            <div aria-label="マナコスト">
              {card.cost.map((color, i) => (
                <span
                  key={i}
                  className={`cost-orb ${color}`}
                  role="img"
                  aria-label={`${MANA_NAMES[color]}マナ1個`}
                >
                  {color === "any" ? "任意" : ""}
                </span>
              ))}
            </div>
            <p>{effectDescription(card)}</p>
          </article>
        ))}
      </section>
      <fieldset className="bag-choices">
        <legend>初期マナ袋（9個）</legend>
        {BAG_CHOICES.map((value) => {
          const counts = bagCounts(style, value);
          return (
            <label key={value}>
              <input
                type="radio"
                name="bag-choice"
                value={value}
                checked={choice === value}
                onChange={() => setChoice(value)}
              />
              {value === "balanced" ? "均等袋" : "流派特化袋"}：赤{counts.red}
              ・青{counts.blue}・黄{counts.yellow}
            </label>
          );
        })}
      </fieldset>
      <div className="style-detail-actions">
        <button onClick={onBack}>戻る</button>
        <button
          className="gold"
          disabled={!canConfirm}
          onClick={() => onConfirm(choice)}
        >
          確定
        </button>
      </div>
    </main>
  );
}
