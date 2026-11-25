import {
  CARDS,
  COLORS,
  STYLES,
  styleDeck,
  type Card,
  type Style,
} from "./battle/rules";
import { buildingDeck } from "./battle/buildingRules";
import { offerCards, validDeck } from "./deckbuilding";
import type { Battle, Color } from "./battle/types";
export const NAMES = [
  "ヴァーン",
  "バドラー",
  "バロン",
  "ミストヴァーン",
  "ザポエラ",
  "クロノダイン",
  "フレンザード",
  "タイ",
  "ポッピュ",
  "ヒュンケム",
  "マラム",
  "レオネ",
  "ラーパルト",
  "ヒヌ",
  "ロンベリク",
  "アヴァン",
];
export interface Person {
  building?: boolean;
  name: string;
  style?: Style;
  deck: readonly Card[];
  initialBag: Color[];
}
export interface Run {
  building?: boolean;
  offered?: string[];
  exchangesLeft?: number;
  king: Person;
  hero: string;
  used: string[];
  usedStyles: Style[];
  selectedStyle?: Style;
  wins: number;
  seed: number;
  phase: "select" | "detail" | "exchange" | "battle" | "inherit" | "end";
  champion?: Person;
  result?: Battle["result"];
}
export type BagChoice = "balanced" | "specialized";
export const BAG_CHOICES: readonly BagChoice[] = ["balanced", "specialized"];
const balanced = { red: 3, blue: 3, yellow: 3 };
const specialized: Record<Style, Record<Color, number>> = {
  力: { red: 4, blue: 2, yellow: 3 },
  護: { red: 2, blue: 4, yellow: 3 },
  技: { red: 2, blue: 3, yellow: 4 },
};
export function bagCounts(
  style: Style,
  choice: BagChoice,
): Readonly<Record<Color, number>> {
  return choice === "balanced" ? balanced : specialized[style];
}
export function initialBag(style: Style, choice: BagChoice): Color[] {
  const counts = bagCounts(style, choice);
  return COLORS.flatMap((color) => Array<Color>(counts[color]).fill(color));
}
export function canChooseStyle(run: Run, style: Style): boolean {
  return Object.hasOwn(STYLES, style) && !run.usedStyles.includes(style);
}
// 詳細の閲覧・取り消しでは英雄の確定、名前抽選、戦闘抽選を行わない。
export function previewStyle(run: Run, style: Style): Run {
  return run.phase === "select" && canChooseStyle(run, style)
    ? { ...run, phase: "detail", selectedStyle: style }
    : run;
}
export function backToStyles(run: Run): Run {
  return run.phase === "detail"
    ? { ...run, phase: "select", selectedStyle: undefined }
    : run;
}
export function newRun(seed: number, building = false): Run {
  return {
    ...(building ? { building: true } : {}),
    king: {
      name: "バドラー",
      deck: CARDS,
      initialBag: initialBag("力", "balanced"),
    },
    hero: "アヴァン",
    used: ["バドラー", "アヴァン"],
    usedStyles: [],
    wins: 0,
    seed: seed >>> 0,
    phase: "select",
  };
}
export function chooseStyle(
  run: Run,
  style: Style,
  choice: BagChoice = "balanced",
): Run {
  if (
    run.phase !== "detail" ||
    run.selectedStyle !== style ||
    !canChooseStyle(run, style) ||
    !BAG_CHOICES.includes(choice)
  )
    return run;
  const next: Run = {
    ...run,
    phase: run.building ? "exchange" : "battle",
    ...(run.building ? { exchangesLeft: 2 } : {}),
    selectedStyle: undefined,
    usedStyles: [...run.usedStyles, style],
    champion: {
      name: run.hero,
      style,
      deck: run.building ? buildingDeck(style) : styleDeck(style),
      ...(run.building ? { building: true } : {}),
      initialBag: initialBag(style, choice),
    },
  };
  return run.building ? offerCards(next) : next;
}
export function settleRun(run: Run, result: Battle["result"]): Run {
  if (
    run.phase !== "battle" ||
    !result ||
    !run.champion ||
    !validDeck(run.champion.deck)
  )
    return run;
  if (result !== "player" || run.wins === 2)
    return {
      ...run,
      phase: "end",
      result,
      wins: run.wins + (result === "player" ? 1 : 0),
    };
  const seed = (Math.imul(run.seed, 1664525) + 1013904223) >>> 0;
  const unused = NAMES.filter((n) => !run.used.includes(n));
  const hero = unused[Math.floor((seed / 4294967296) * unused.length)];
  return {
    ...run,
    wins: run.wins + 1,
    phase: "inherit",
    result,
    seed,
    hero,
    used: [...run.used, hero],
  };
}
export function nextHero(run: Run): Run {
  return run.phase === "inherit" &&
    !!run.champion &&
    validDeck(run.champion.deck)
    ? { ...run, king: run.champion!, phase: "select", champion: undefined }
    : run;
}
