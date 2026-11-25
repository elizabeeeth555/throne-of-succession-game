import { useEffect, useRef, useState } from "react";
import { BUILDING_CARDS } from "../battle/buildingRules";
import type { Run } from "../run";
import { CardDetail, effectDescription } from "./CardDetail";
import { MANA_NAMES } from "./ManaOrb";
import type { Card } from "../battle/rules";

function ExchangeCost({ card }: { card: Card }) {
  return (
    <span className="exchange-cost" aria-label="マナコスト">
      {card.cost.map((color, index) => (
        <span
          key={index}
          className={`cost-orb ${color}`}
          role="img"
          aria-label={`${MANA_NAMES[color]}マナ1個`}
        >
          {color === "any" ? "任意" : ""}
        </span>
      ))}
    </span>
  );
}

export function DeckExchange({
  run,
  onExchange,
  onSkip,
}: {
  run: Run;
  onExchange: (incoming: string, outgoing: string) => void;
  onSkip: () => void;
}) {
  // 仮選択・詳細開閉ではRunを更新せず、確定と見送りだけを親へ通知する。
  const [incoming, setIncoming] = useState<string>();
  const [outgoing, setOutgoing] = useState<string>();
  const [detail, setDetail] = useState<{ card: Card; anchor: HTMLButtonElement }>();
  const heading = useRef<HTMLHeadingElement>(null);
  // Appは交換機会ごとのkeyで再生成する。同じ機会での連打だけを抑止する。
  const submitted = useRef(false);
  const offers = (run.offered ?? [])
    .map((id) => BUILDING_CARDS.find((c) => c.id === id))
    .filter((card): card is Card => !!card);
  const candidate = offers.find((c) => c.id === incoming);
  const replaced = run.champion!.deck.find((c) => c.id === outgoing);

  useEffect(() => {
    heading.current?.focus({ preventScroll: true });
  }, [incoming]);

  const showOffer = (card: Card, featured: boolean) => {
    const content = (
      <>
        <span className="exchange-name">{card.name}</span>
        <ExchangeCost card={card} />
        <span className="exchange-effect">{effectDescription(card)}</span>
      </>
    );
    return (
      <article
        className={`exchange-offer ${card.cost[0]}${featured ? " exchange-featured" : ""}`}
        key={card.id}
      >
        {featured ? (
          <div className="exchange-offer-select">{content}</div>
        ) : (
          <button
            className="exchange-offer-select"
            aria-label={`${card.name}を獲得候補に選ぶ`}
            onClick={() => {
              setIncoming(card.id);
              setOutgoing(undefined);
            }}
          >
            {content}
          </button>
        )}
        <button
          className="exchange-offer-detail"
          aria-label={`${card.name}の詳細`}
          aria-haspopup="dialog"
          onClick={(e) => setDetail({ card, anchor: e.currentTarget })}
        >
          詳細
        </button>
      </article>
    );
  };

  return (
    <main className="top-screen deck-exchange deck-exchange--reworked">
      <header className="exchange-header">
        <h1>カード交換</h1>
        <small>残り{run.exchangesLeft}回</small>
      </header>
      <section className="exchange-main" aria-labelledby="exchange-step">
        <h2 id="exchange-step" ref={heading} tabIndex={-1}>
          {candidate ? "カード入れ替え" : "獲得候補"}
        </h2>
        {candidate ? showOffer(candidate, true) : (
          <div className="exchange-offers">
            {offers.map((c) => showOffer(c, false))}
            {!offers.length && <p>獲得できる候補はありません。</p>}
          </div>
        )}
      </section>
      <section className="exchange-deck" aria-labelledby="exchange-deck-heading">
        <h2 id="exchange-deck-heading">
          {candidate ? "入れ替えるカードを選択" : "現在のデッキ（タップで詳細）"}
        </h2>
        <div className="exchange-deck-list">
          {run.champion!.deck.map((card) => (
            <article className="exchange-deck-item" key={card.id}>
              <button
                className="exchange-deck-card"
                aria-label={candidate ? `${card.name}と入れ替える` : `${card.name}の詳細`}
                aria-pressed={candidate ? outgoing === card.id : undefined}
                aria-haspopup={candidate ? undefined : "dialog"}
                onClick={(e) => {
                  if (candidate) setOutgoing(card.id);
                  else setDetail({ card, anchor: e.currentTarget });
                }}
              >
                <span className="exchange-name">{card.name}</span>
                <ExchangeCost card={card} />
              </button>
              {candidate && (
                <button
                  className="exchange-deck-detail"
                  aria-label={`現在の${card.name}の詳細`}
                  aria-haspopup="dialog"
                  onClick={(e) => setDetail({ card, anchor: e.currentTarget })}
                >
                  詳細
                </button>
              )}
            </article>
          ))}
        </div>
      </section>
      <div className="exchange-actions">
        {candidate ? (
          <>
            <button onClick={() => {
              setIncoming(undefined);
              setOutgoing(undefined);
            }}>キャンセル</button>
            <button
              className="gold"
              disabled={!replaced}
              onClick={() => {
                if (!replaced || submitted.current) return;
                submitted.current = true;
                onExchange(candidate.id, replaced.id);
              }}
            >
              確定
            </button>
          </>
        ) : (
          <button onClick={() => {
            if (submitted.current) return;
            submitted.current = true;
            onSkip();
          }}>獲得しない</button>
        )}
      </div>
      {detail && (
        <CardDetail
          card={detail.card}
          anchor={detail.anchor}
          canUse={false}
          onClose={() => setDetail(undefined)}
        />
      )}
    </main>
  );
}
