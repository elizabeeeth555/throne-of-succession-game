import { COLORS, validAmplifyPayment, type Battle, type Color } from "../battle";
import type { DialogMode } from "../app/useBattle";
import { ManaOrb, MANA_NAMES } from "./ManaOrb";

const DIALOG_TEXT = {
  save: {
    label: "マナ保存",
    title: "次のターンへ残すマナ",
    description: "新規マナを0〜2個選択。持ち越しは失効し、再保存できません。",
    confirm: "個保存して終了",
  },
  amplify: {
    label: "増幅のマナ選択",
    title: "増幅のマナ選択",
    description: "黄を含む2個を選択。↶ は持ち越し、印なしは新規。選んだマナだけを消費します。",
    confirm: "確定",
  },
  convert: {
    label: "マナ変換",
    title: "マナ変換",
    description: "マナ1個と変更先の色を選んでください。",
    confirm: "変換を確定",
  },
} as const;

const RESULT_TITLES: Record<NonNullable<Battle["result"]>, string> = {
  draw: "引き分け",
  player: "勝利 — 王座はあなたに",
  boss: "敗北 — 王は待っている",
};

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
  onExit: () => void;
};

export function BattleDialog({
  state, dialog, selected, color, onSelectMana,
  onChangeColor, onClose, onConfirm, onRestart, onExit,
}: Props) {
  if (!state.result && !dialog) return null;

  const copy = DIALOG_TEXT[dialog ?? "save"];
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
        aria-label={state.result ? "戦闘結果" : copy.label}
      >
        {state.result ? (
          <>
            <h2>{RESULT_TITLES[state.result]}</h2>
            <div className="battle-result-actions">
              <button className="gold" onClick={onRestart}>もう一度</button>
              <button onClick={onExit}>メニューに戻る</button>
            </div>
          </>
        ) : (
          <>
            <h2>{copy.title}</h2>
            <p>{copy.description}</p>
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
                {dialog === "save" ? selected.length + copy.confirm : copy.confirm}
              </button>
            </div>
          </>
        )}
      </section>
    </div>
  );
}
