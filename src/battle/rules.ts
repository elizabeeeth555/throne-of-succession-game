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
