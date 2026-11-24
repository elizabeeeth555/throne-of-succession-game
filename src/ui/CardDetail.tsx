import { useId, useLayoutEffect, useRef } from "react";
import { RULES } from "../battle";
import { MANA_NAMES } from "./ManaOrb";
import "../styles/card-detail.css";

import type { Card } from "../battle/rules";

// 戦闘状態を受け取らず、カード定義と固定ルールだけから全文を表示する。
export function effectDescription(card: Card): string {
  if (card.description) return card.description;
  if (card.id === "amplify") {
    return `次に使用するカード1枚が持つ正のダメージ値・バリア値に＋${RULES.amplification}する。反撃上限は強化しない。次のカードに適用すると解除され、未使用ならターン終了時に失効する。`;
  }
  if (card.counter > 0) {
    const counterEffect = card.counterIgnoresBarrier
      ? "反撃は相手のバリアを消費せずHPへ直接適用し、"
      : "反撃にも相手のバリアが作用し、";
    const expiry = card.counterIgnoresBarrier
      ? "迎撃待機は次の自ターン開始時に失効する。バリアは結界展延で持ち越す場合を除き、同時に失効する。"
      : "バリアと反撃待機は次の自ターン開始時に失効する。";
    return `バリア${card.barrier}を獲得する。自分の全バリアが吸収した通常攻撃ダメージを、累計${card.counter}まで反撃する。${counterEffect}反撃による反撃は発生しない。${expiry}`;
  }
  if (card.damage > 0) return `${card.damage}ダメージを与える。`;
  return `バリア${card.barrier}を獲得する。次の自ターン開始時に失効する。`;
}

type Props = {
  card: Card;
  anchor: Pick<HTMLElement, "isConnected" | "focus">;
  canUse: boolean;
  onUse?: () => void;
  onClose: () => void;
};

export function CardDetail({ card, anchor, canUse, onUse, onClose }: Props) {
  const ref = useRef<HTMLDialogElement>(null);
  const title = useId();
  const description = useId();
  const consumed = useRef(false);
  useLayoutEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => {
      dialog.close();
      if (anchor.isConnected) anchor.focus({ preventScroll: true });
    };
  }, [anchor]);

  function useCard() {
    // 同じモーダルからの連打・キーリピートでも実行は1回だけ。
    if (!onUse || !canUse || consumed.current) return;
    consumed.current = true;
    onUse();
  }

  return (
    <dialog
      ref={ref}
      className="card-detail"
      aria-labelledby={title}
      aria-describedby={description}
      onClick={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
      onCancel={(event) => {
        event.preventDefault();
        onClose();
      }}
    >
      <div className="card-detail-content">
        <h2 id={title}>{card.name}</h2>
        <div className="card-detail-cost" aria-label="マナコスト">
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
        </div>
        <p id={description} className="card-detail-effect">
          {effectDescription(card)}
        </p>
        <div className="card-detail-actions">
          <button autoFocus onClick={onClose}>
            閉じる
          </button>
          {onUse && (
            <button className="gold" disabled={!canUse} onClick={useCard}>
              使用する
            </button>
          )}
        </div>
      </div>
    </dialog>
  );
}
