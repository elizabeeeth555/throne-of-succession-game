import { bossManaSlots, COLORS, RULES, type Battle, type Side } from "../battle";
import { ManaOrb, MANA_NAMES } from "./ManaOrb";

type Props = { state: Battle; side: Side };

export function ManaPanel({ state, side }: Props) {
  const fighter = state[side];
  const drawn = side === "boss"
    ? bossManaSlots(state)
    : fighter.mana.filter((mana) => !mana.old);
  const pool = fighter.pool.length
    ? fighter.pool
    : fighter.mana.filter((mana) => mana.old);

  return (
    <div className="mana">
      <div>
        <small>
          {side === "boss" && state.turn === "player"
            ? "次回抽選予告（行動予告ではありません）"
            : "抽選済マナ / 使用可能"}
        </small>
        <div className="slots">
          {drawn.map((mana, index) => mana
            ? <ManaOrb key={mana.id} mana={mana} />
            : <span className="empty" key={index} />)}
        </div>
      </div>
      <div className="reserves">
        <div>
          <small>マナ袋（残り）</small>
          <p>
            {COLORS.map((color) => (
              <span key={color} className={"count " + color}>
                {MANA_NAMES[color]} ×{fighter.bag.filter((token) => token === color).length}{" "}
              </span>
            ))}
          </p>
        </div>
        <div>
          <small>マナプール / {RULES.pool}枠</small>
          <div className="slots">
            {Array.from({ length: RULES.pool }, (_, index) => {
              const mana = pool[index];
              return mana
                ? <ManaOrb key={mana.id} mana={mana} />
                : <span className="empty" key={index} />;
            })}
          </div>
        </div>
      </div>
      <small>マナ変換（無効） · 持ち越し ↶ は再保存不可</small>
    </div>
  );
}
