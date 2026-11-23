import { useState } from "react";
import { play, deckOf } from "../battle/engine";
import { legalPayments } from "../battle/mana";
import { COLORS } from "../battle/rules";
import type { Battle, EffectChoice } from "../battle/types";
import { MANA_NAMES } from "./ManaOrb";
// 選択中はローカルUIだけを変更し、確定した支払いと効果選択を一括でコアへ渡す。
export function EffectDialog({
  state,
  index,
  onCancel,
  onConfirm,
}: {
  state: Battle;
  index: number;
  onCancel: () => void;
  onConfirm: (ids: number[], options: EffectChoice) => void;
}) {
  const card = deckOf(state)[index],
    actor = state[state.turn],
    enemy = state[state.turn === "player" ? "boss" : "player"];
  const [ids, setIds] = useState<number[]>(
    () => legalPayments(actor.mana, card.cost).next().value ?? [],
  );
  const [options, setOptions] = useState<EffectChoice>({});
  const valid = play(state, index, ids, options) !== state;
  const targets =
    card.id === "deprive"
      ? enemy.pool
      : actor.mana.filter((m) => !ids.includes(m.id));
  return (
    <div className="overlay">
      <section
        className="modal"
        role="dialog"
        aria-modal="true"
        aria-label={`${card.name}の選択`}
      >
        <h2>{card.name}：支払いマナ</h2>
        <div className="effect-options">
          {actor.mana.map((m) => (
            <button
              key={m.id}
              aria-pressed={ids.includes(m.id)}
              onClick={() => {
                setIds(
                  ids.includes(m.id)
                    ? ids.filter((id) => id !== m.id)
                    : ids.length < card.cost.length
                      ? [...ids, m.id]
                      : [m.id],
                );
                setOptions({});
              }}
            >
              <span
                className={`cost-orb ${m.color}`}
                aria-label={MANA_NAMES[m.color]}
              />
              <small>
                #{m.id} {m.old ? "持越" : "新規"}
                {m.tuned ? "＋2" : ""}
              </small>
            </button>
          ))}
        </div>
        {["tune", "deprive"].includes(card.id) && (
          <>
            <p>効果対象</p>
            <div className="effect-options">
              {targets.map((m) => (
                <button
                  key={m.id}
                  aria-pressed={options.targetId === m.id}
                  onClick={() => setOptions({ ...options, targetId: m.id })}
                >
                  <span
                    className={`cost-orb ${m.color}`}
                    aria-label={MANA_NAMES[m.color]}
                  />
                  <small>
                    #{m.id} {m.old ? "持越" : "新規"}
                  </small>
                </button>
              ))}
            </div>
          </>
        )}
        {card.id === "tune" && (
          <div className="effect-options">
            {COLORS.map((color) => (
              <button
                key={color}
                aria-pressed={options.color === color}
                onClick={() => setOptions({ ...options, color })}
              >
                <span
                  className={`cost-orb ${color}`}
                  aria-label={MANA_NAMES[color]}
                />
              </button>
            ))}
          </div>
        )}
        {actor.ignition &&
          actor.mana.filter((m) => ids.includes(m.id) && m.color === "red")
            .length > 1 && (
            <>
              <p>返却する赤マナ</p>
              {actor.mana
                .filter((m) => ids.includes(m.id) && m.color === "red")
                .map((m) => (
                  <button
                    key={m.id}
                    aria-pressed={options.returnId === m.id}
                    onClick={() => setOptions({ ...options, returnId: m.id })}
                  >
                    #{m.id} {m.old ? "持越" : "新規"}
                  </button>
                ))}
            </>
          )}
        <div>
          <button onClick={onCancel}>キャンセル</button>
          <button disabled={!valid} onClick={() => onConfirm(ids, options)}>
            確定
          </button>
        </div>
      </section>
    </div>
  );
}
