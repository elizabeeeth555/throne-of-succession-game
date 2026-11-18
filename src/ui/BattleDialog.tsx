import { COLORS, validAmplifyPayment, type Battle, type Color } from "../battle";
import type { DialogMode } from "../app/useBattle";
import { ManaOrb, MANA_NAMES } from "./ManaOrb";

type Props = {
  state: Battle;
  dialog: DialogMode | null;
  selected: number[];
  color: Color;
  onSelectMana: (id: number) => void;
  onChangeColor: (color: Color) => void;
  onClose: () => void;
  onConfirm: () => void;
  onRestart: () => void;
};

export function BattleDialog({
  state, dialog, selected, color, onSelectMana,
  onChangeColor, onClose, onConfirm, onRestart,
}: Props) {
  const invalidAmplify = dialog === "amplify" && !validAmplifyPayment(state, selected);
  const invalidConversion = dialog === "convert"
    && (selected.length !== 1
      || state.player.mana.find((mana) => mana.id === selected[0])?.color === color);

  return (
    <div className="overlay">
      <section
        className="modal"
        role="dialog"
        aria-modal="true"
        aria-label={
          state.result ? "戦闘結果"
            : dialog === "save" ? "マナ保存"
            : dialog === "amplify" ? "増幅のマナ選択"
            : "マナ変換"
        }
      >
        {state.result ? (
          <>
            <h2>
              {state.result === "draw" ? "引き分け"
                : state.result === "player" ? "勝利 — 王座はあなたに"
                : "敗北 — 王は待っている"}
            </h2>
            <button className="gold" onClick={onRestart}>もう一度</button>
          </>
        ) : (
          <>
            <h2>
              {dialog === "save" ? "次のターンへ残すマナ"
                : dialog === "amplify" ? "増幅のマナ選択"
                : "マナ変換"}
            </h2>
            <p>
              {dialog === "save"
                ? "新規マナを0〜2個選択。持ち越しは失効し、再保存できません。"
                : dialog === "amplify"
                  ? "黄を含む2個を選択。↶ は持ち越し、印なしは新規。選んだマナだけを消費します。"
                  : "マナ1個と変更先の色を選んでください。"}
            </p>
            <div className="slots">
              {state.player.mana
                .filter((mana) => dialog !== "save" || !mana.old)
                .map((mana) => (
                  <ManaOrb
                    key={mana.id} mana={mana}
                    selected={selected.includes(mana.id)}
                    onClick={() => onSelectMana(mana.id)}
                  />
                ))}
            </div>
            {dialog === "convert" && (
              <label>
                変更先{" "}
                <select
                  value={color}
                  onChange={(event) => onChangeColor(event.target.value as Color)}
                >
                  {COLORS.map((option) => (
                    <option key={option} value={option}>{MANA_NAMES[option]}</option>
                  ))}
                </select>
              </label>
            )}
            <div className="actions">
              <button onClick={onClose}>{dialog === "amplify" ? "キャンセル" : "戻る"}</button>
              <button
                className="gold"
                disabled={invalidAmplify || invalidConversion}
                onClick={onConfirm}
              >
                {dialog === "save" ? selected.length + "個保存して終了"
                  : dialog === "amplify" ? "確定"
                  : "変換を確定"}
              </button>
            </div>
          </>
        )}
      </section>
    </div>
  );
}
