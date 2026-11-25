import { RULES, type Battle, type Side } from "../battle";
import type { DialogMode } from "../app/useBattle";
import { CardHand } from "./CardHand";
import { ManaPanel } from "./ManaPanel";

type Props = {
  state: Battle;
  side: Side;
  active: boolean;
  dialogOpen: boolean;
  onOpenDialog: (mode: DialogMode) => void;
  onInspect: (index: number, anchor: HTMLButtonElement) => void;
};

export function BattlePanel({
  state,
  side,
  active,
  dialogOpen,
  onOpenDialog,
  onInspect,
}: Props) {
  const fighter = state[side];
  return (
    <section className={"panel " + side}>
      <div className="health">
        <small>
          {fighter.name
            ? `${side === "boss" ? "王" : "英雄"} ${fighter.name}`
            : side === "boss"
              ? "THE KING / ボス"
              : "CHALLENGER / 自分"}
        </small>
        <h2>
          HP {fighter.hp}
          <span> / {RULES.hp}</span>
        </h2>
        <meter min="0" max={RULES.hp} value={fighter.hp} />
        <p>
          バリア {fighter.barrier} · 迎撃残量 {fighter.counter}{" "}
          {fighter.amp
            ? `· 増幅${fighter.ampMultiplier ? `×1.5（${fighter.ampTurns === 1 && state.turn === side ? "この自ターン終了" : "次の自ターン終了"}まで）` : "＋6待機"}`
            : ""}
          {fighter.zanshinPending ? " · 残心待機" : ""}
          {fighter.zanshinBonus ? ` · 残心＋${fighter.zanshinBonus}` : ""}
          {fighter.parryPending
            ? ` · 受け流し${fighter.parryTriggered ? "成立" : "待機"}`
            : ""}
          {fighter.barrierCarry ? (
            <span title="次の相手ターン終了時に残ったバリアを1回だけ持ち越す。迎撃待機は延長しない。">
              {" "}
              · 展延待機
            </span>
          ) : null}
        </p>
      </div>
      <CardHand
        state={state}
        side={side}
        active={active}
        dialogOpen={dialogOpen}
        onInspect={onInspect}
      />
      <ManaPanel state={state} side={side} />
      {side === "player" && (
        <div className="actions">
          <button
            disabled={
              !RULES.conversionEnabled ||
              !active ||
              dialogOpen ||
              !fighter.conversions ||
              !fighter.mana.length
            }
            onClick={() => onOpenDialog("convert")}
          >
            マナ変換（無効）
          </button>
          <button
            className="gold"
            disabled={!active || dialogOpen}
            onClick={() => onOpenDialog("save")}
          >
            ターン終了
          </button>
        </div>
      )}
    </section>
  );
}
