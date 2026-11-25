import type { Color } from "./types";

export const COLORS: Color[] = ["red", "blue", "yellow"];
export const RULES = {
  hp: 40,
  bag: 3,
  draw: 3,
  pool: 2,
  conversions: 2,
  conversionEnabled: false,
  // STEP 2の試遊値。正のダメージ・バリアへの固定加算（反撃上限は対象外）。
  amplification: 6,
};
export const CARDS = [
  {
    id: "slash",
    name: "斬撃",
    cost: ["red"],
    damage: 6,
    barrier: 0,
    counter: 0,
    icon: "⚔",
  },
  {
    id: "heavy",
    name: "重撃",
    cost: ["red", "red"],
    damage: 12,
    barrier: 0,
    counter: 0,
    icon: "✹",
  },
  {
    id: "guard",
    name: "防御",
    cost: ["blue"],
    damage: 0,
    barrier: 6,
    counter: 0,
    icon: "⬡",
  },
  {
    id: "amplify",
    name: "増幅",
    cost: ["yellow", "any"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "⇈",
  },
  {
    id: "intercept",
    name: "迎撃",
    cost: ["blue", "blue"],
    damage: 0,
    barrier: 8,
    counter: 8,
    icon: "⟳",
  },
] as const;

export interface Card {
  id: string;
  name: string;
  cost: readonly (Color | "any")[];
  damage: number;
  barrier: number;
  counter: number;
  counterIgnoresBarrier?: boolean;
  icon: string;
  description?: string;
  ampMultiplier?: number;
}
export const M2_CARDS: readonly Card[] = [
  ...CARDS.map((c) =>
    c.id === "heavy"
      ? { ...c, damage: 14 }
      : c.id === "intercept"
        ? {
            ...c,
            cost: ["blue", "any"] as const,
            barrier: 6,
            counterIgnoresBarrier: true,
          }
        : c.id === "amplify"
          ? {
              ...c,
              description:
                "次カードの正のダメージ・バリアに＋6。反撃上限は強化しない。未使用なら次の自ターン開始時に失効。",
            }
          : c,
  ),
  {
    id: "ignite",
    name: "点火",
    cost: ["yellow"],
    damage: 3,
    barrier: 0,
    counter: 0,
    icon: "♨",
    description:
      "3ダメージ。次カードで支払った赤マナ1個を返却。赤なしでも待機を消費。ターン終了で失効。",
  },
  {
    id: "barrierRelease",
    name: "護壁解放",
    cost: ["red", "any"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "✹",
    description:
      "自分の現在バリアをすべて消費し、その量と同じダメージを与える。上限なし。バリア0なら0ダメージ。敵のバリアは通常どおり適用。迎撃待機は解除しない。",
  },
  {
    id: "barrierExtension",
    name: "結界展延",
    cost: ["yellow"],
    damage: 0,
    barrier: 4,
    counter: 0,
    icon: "◇",
    description:
      "バリア4を獲得。次の相手ターン終了時に残った全バリアを次の自ターンへ1回だけ持ち越す。0なら持ち越さない。防御・迎撃のバリアも対象。迎撃待機は延長しない。さらに持ち越すには次の自ターンで再使用する。",
  },
  {
    id: "tune",
    name: "調律",
    cost: ["yellow"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "♮",
    description:
      "支払いと別の未使用マナを別色に変更し、自分の袋からマナ1個を即時抽選。追加マナは使用・保存可能。色変更したマナの保存資格は維持。",
  },
  {
    id: "deprive",
    name: "剥奪",
    cost: ["yellow", "blue"],
    damage: 6,
    barrier: 0,
    counter: 0,
    icon: "✕",
    description:
      "6ダメージ。敵の保存マナ1個を選んで破壊。保存マナがなければバリア4。",
  },
  {
    id: "branch",
    name: "分岐術",
    cost: ["yellow", "any"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "⑂",
    description:
      "任意枠の色で分岐。赤：9ダメージ／青：バリア9／黄：4ダメージ＋バリア4＋マナ1個抽選。追加マナは保存可能。",
  },
];
export const STYLES = {
  力: ["slash", "guard", "heavy", "ignite", "amplify"],
  護: ["slash", "guard", "intercept", "barrierRelease", "barrierExtension"],
  技: ["slash", "guard", "tune", "deprive", "branch"],
} as const;
export type Style = keyof typeof STYLES;
export const styleDeck = (style: Style): Card[] =>
  STYLES[style].map((id) => M2_CARDS.find((c) => c.id === id)!);
