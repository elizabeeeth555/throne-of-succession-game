import { CARDS, styleDeck, type Card, type Style } from "./battle/rules";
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
  name: string;
  style?: Style;
  deck: readonly Card[];
  initialBag: Color[];
}
export interface Run {
  king: Person;
  hero: string;
  used: string[];
  wins: number;
  seed: number;
  phase: "select" | "battle" | "inherit" | "end";
  champion?: Person;
  result?: Battle["result"];
}
const bag = (): Color[] =>
  ["red", "blue", "yellow"].flatMap((c) => Array<Color>(3).fill(c as Color));
export function newRun(seed: number): Run {
  return {
    king: { name: "バドラー", deck: CARDS, initialBag: bag() },
    hero: "アヴァン",
    used: ["バドラー", "アヴァン"],
    wins: 0,
    seed: seed >>> 0,
    phase: "select",
  };
}
export function chooseStyle(run: Run, style: Style): Run {
  if (run.phase !== "select" || style === run.king.style) return run;
  return {
    ...run,
    phase: "battle",
    champion: {
      name: run.hero,
      style,
      deck: styleDeck(style),
      initialBag: bag(),
    },
  };
}
export function settleRun(run: Run, result: Battle["result"]): Run {
  if (run.phase !== "battle" || !result) return run;
  if (result !== "player" || run.wins === 4)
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
  return run.phase === "inherit"
    ? { ...run, king: run.champion!, phase: "select", champion: undefined }
    : run;
}
