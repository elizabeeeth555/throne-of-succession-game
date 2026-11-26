import {
  bossManaSlots,
  COLORS,
  RULES,
  type Battle,
  type Side,
} from "../battle";
import { ManaOrb, MANA_NAMES } from "./ManaOrb";
import { bombRules } from "../battle/mana";

type Props = { state: Battle; side: Side };

export function ManaPanel({ state, side }: Props) {
  const fighter = state[side];
  const building = state.player.building || state.boss.building;
  const colors = building ? ([...COLORS, "white", "bomb"] as const) : COLORS;
  const drawn =
    side === "boss"
      ? bossManaSlots(state)
      : fighter.mana.filter((mana) => !mana.old);
  const pool = fighter.pool.length
    ? fighter.pool
    : fighter.mana.filter((mana) => mana.old);

  return (
    <div className="mana">
      <div className="mana-current">
        <small>
          {side === "boss" && state.turn === "player"
            ? "次回抽選予告（行動予告ではありません）"
            : "抽選済マナ / 使用可能"}
        </small>
        <div
          className="slots current-slots"
          aria-label={
            side === "boss" && state.turn === "player"
              ? "次回抽選予告"
              : "抽選済み使用可能マナ"
          }
        >
          {drawn.map((mana, index) =>
            mana ? (
              <ManaOrb key={`mana-${mana.id}`} mana={mana} />
            ) : (
              <span className="empty" key={`empty-${index}`} />
            ),
          )}
        </div>
      </div>
      <div className="reserves">
        <div>
          <small>マナ袋（残り）</small>
          <div
            className="bag-orbs"
            role="img"
            aria-label={colors
              .map(
                (color) =>
                  `${MANA_NAMES[color]}マナ${fighter.bag.filter((token) => token === color).length}個`,
              )
              .join("、")}
          >
            {colors.flatMap((color) =>
              fighter.bag
                .filter((token) => token === color)
                .map((_, index) => (
                  <span
                    key={`${color}-${index}`}
                    className={`bag-orb ${color}`}
                    aria-hidden="true"
                  />
                )),
            )}
          </div>
        </div>
        <div
          className="mana-pool"
          role="group"
          aria-label="マナプール（最大2個）"
        >
          <small>マナプール / {RULES.pool}枠</small>
          <div className="slots pool-slots">
            {Array.from({ length: RULES.pool }, (_, index) => {
              const mana = pool[index];
              return mana ? (
                <ManaOrb key={`mana-${mana.id}`} mana={mana} />
              ) : (
                <span className="empty" key={`empty-${index}`} />
              );
            })}
          </div>
        </div>
      </div>
      {building && (
        <details className="refill-info">
          <summary>補充構成・特殊マナ</summary>
          <p>
            白{fighter.bag.filter((c) => c === "white").length}・爆弾
            {fighter.bag.filter((c) => c === "bomb").length}（現在の袋）
          </p>
          <p>
            補充：
            {COLORS.map(
              (color) =>
                `${MANA_NAMES[color]}${(fighter.refillBag ?? fighter.initialBag ?? []).filter((c) => c === color).length}`,
            ).join("・")}
          </p>
          <p>白は1個分を任意色で支払い。爆弾は抽選枠を消費して{bombRules(state).damage}ダメージ（未解決は同時{bombRules(state).limit}個まで）。</p>
        </details>
      )}
      <small>マナ変換（無効） · 持ち越し ↶ は再保存不可</small>
    </div>
  );
}
