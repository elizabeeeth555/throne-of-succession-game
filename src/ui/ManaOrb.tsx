import type { Color, Mana } from "../battle";

export const MANA_NAMES: Record<Color | "any", string> = {
  any: "任意",
  red: "赤",
  blue: "青",
  yellow: "黄",
};

type Props = {
  mana: Mana;
  selected?: boolean;
  onClick?: () => void;
};

export function ManaOrb({ mana, selected = false, onClick }: Props) {
  return (
    <button
      className={["orb", mana.color, selected ? "selected" : ""].filter(Boolean).join(" ")}
      onClick={onClick}
      disabled={!onClick}
      aria-label={MANA_NAMES[mana.color] + "マナ" + (mana.old ? "・持ち越し" : "・新規") + " #" + mana.id}
      title={mana.old ? "持ち越し：このターン終了で失効・再保存不可" : MANA_NAMES[mana.color]}
    >
      {mana.old ? "↶" : ""}
    </button>
  );
}
