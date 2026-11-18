import { COLORS, RULES } from "./rules";
import type { Battle, Color, Mana, Side } from "./types";

function random(s: Battle) {
  s.seed = (Math.imul(s.seed, 1664525) + 1013904223) >>> 0;
  return s.seed / 4294967296;
}
// Draws remove physical tokens. An empty bag stays empty until the next draw.
export function draw(s: Battle, side: Side, n: number) {
  const f = s[side];
  const tokens: Mana[] = [];
  for (let i = 0; i < n; i++) {
    if (!f.bag.length)
      f.bag = COLORS.flatMap((c) => Array<Color>(RULES.bag).fill(c));
    const color = f.bag.splice(Math.floor(random(s) * f.bag.length), 1)[0];
    tokens.push({ id: s.nextId++, color, old: false });
  }
  return tokens;
}
// Enumerate tiny payments and choose the one spending most expiring tokens.
// The same planner validates and executes costs, so wildcard mana cannot be reused.
export function payment(
  mana: Mana[],
  cost: readonly (Color | "any")[],
): number[] | undefined {
  let best: number[] | undefined;
  let oldCount = -1;
  function choose(step: number, ids: number[]) {
    if (step === cost.length) {
      const count = mana.filter((m) => m.old && ids.includes(m.id)).length;
      if (count > oldCount) {
        best = ids;
        oldCount = count;
      }
      return;
    }
    for (const m of mana)
      if (
        !ids.includes(m.id) &&
        (cost[step] === "any" || cost[step] === m.color)
      )
        choose(step + 1, [...ids, m.id]);
  }
  choose(0, []);
  return best;
}

export function validAmplifyPayment(
  s: Battle,
  ids: readonly number[],
): boolean {
  return (
    ids.length === 2 &&
    new Set(ids).size === 2 &&
    ids.every((id) => s[s.turn].mana.some((m) => m.id === id)) &&
    s[s.turn].mana.some((m) => ids.includes(m.id) && m.color === "yellow")
  );
}
