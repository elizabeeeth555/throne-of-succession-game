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
      f.bag = [...(f.initialBag ?? COLORS.flatMap((c) => Array<Color>(RULES.bag).fill(c)))];
    const color = f.bag.splice(Math.floor(random(s) * f.bag.length), 1)[0];
    tokens.push({ id: s.nextId++, color, old: false });
  }
  return tokens;
}
type ManaCost = readonly (Color | "any")[];

// 固定色を先に満たせば、残りのトークンはanyへ割り当てられる。
// 指定順に意味を持たせず、物理IDの重複や存在しないIDもここで拒否する。
export function validPayment(
  mana: readonly Mana[],
  cost: ManaCost,
  ids: readonly number[],
): boolean {
  if (ids.length !== cost.length || new Set(ids).size !== ids.length)
    return false;
  const selected: Mana[] = [];
  for (const id of ids) {
    const matches = mana.filter((m) => m.id === id);
    if (matches.length !== 1) return false;
    selected.push(matches[0]);
  }
  for (const color of COLORS) {
    if (
      selected.filter((m) => m.color === color).length <
      cost.filter((c) => c === color).length
    )
      return false;
  }
  return true;
}

// 組合せとして列挙するため、同じ支払い集合の順列は生成しない。
// 同色でもID・持ち越し期限が違えば、それぞれの候補として保持する。
export function* legalPayments(
  mana: readonly Mana[],
  cost: ManaCost,
): Generator<number[]> {
  function* choose(start: number, ids: number[]): Generator<number[]> {
    if (ids.length === cost.length) {
      if (validPayment(mana, cost, ids)) yield ids;
      return;
    }
    for (let i = start; i <= mana.length - (cost.length - ids.length); i++) {
      yield* choose(i + 1, [...ids, mana[i].id]);
    }
  }
  yield* choose(0, []);
}

// 通常の自動支払いは、持ち越しの消費数を最大にする従来方針を維持する。
export function payment(mana: Mana[], cost: ManaCost): number[] | undefined {
  let best: number[] | undefined;
  let oldCount = -1;
  for (const ids of legalPayments(mana, cost)) {
    const count = mana.filter((m) => m.old && ids.includes(m.id)).length;
    if (count > oldCount) {
      best = ids;
      oldCount = count;
    }
  }
  return best;
}

export function validAmplifyPayment(
  s: Battle,
  ids: readonly number[],
): boolean {
  return validPayment(s[s.turn].mana, ["yellow", "any"], ids);
}
