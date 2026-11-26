import { COLORS, RULES } from "./rules";
import { BUILDING_RULES } from "./buildingRules";
import { checkResult, damage } from "./combat";
import type {
  Battle,
  Color,
  Mana,
  Side,
  EffectChoice,
  BagChange,
} from "./types";

export function random(s: Battle) {
  s.seed = (Math.imul(s.seed, 1664525) + 1013904223) >>> 0;
  return s.seed / 4294967296;
}
export function bombRules(s: Battle) {
  // 初代王も構築PoCの相手なら同じ爆発を受ける。交換なしの旧試遊値は維持する。
  return s.player.building || s.boss.building
    ? { damage: BUILDING_RULES.bombDamage, limit: BUILDING_RULES.bombLimit }
    : { damage: 2, limit: 1 };
}
export function unresolvedBombs(s: Battle, side: Side) {
  // draw()は抽選と爆発を同期解決する。未解決で残るのはボス予告／開始待ちだけ。
  // 行動中のdrawnは爆発済みの履歴なので、袋との合算には含めない。
  const reserved = side === "boss" && s.turn === "player" ? s.boss.drawn : [];
  return s[side].bag.filter((c) => c === "bomb").length +
    reserved.filter((m) => m.color === "bomb").length;
}
export function ensureBag(s: Battle, side: Side) {
  const f = s[side];
  if (!f.bag.length) {
    f.bag = [
      ...(f.refillBag ??
        f.initialBag ??
        COLORS.flatMap((c) => Array<Color>(RULES.bag).fill(c))),
    ];
    if (s.player.building || s.boss.building)
      f.bagSlots = f.bag.map((_, i) => i);
    if (s.player.building || s.boss.building)
      s.log = [
        ...s.log,
        `${side === "player" ? "自分" : "ボス"}：袋を補充（${COLORS.map((c) => `${c}:${f.bag.filter((x) => x === c).length}`).join("／")}）`,
      ].slice(-60);
  }
  if (
    (s.player.building || s.boss.building) &&
    f.bagSlots?.length !== f.bag.length
  )
    f.bagSlots = f.bag.map((_, i) => i);
}
export function explode(s: Battle, side: Side, token: Mana) {
  const f = s[side],
    hp = f.hp;
  const absorbed = damage(f, bombRules(s).damage);
  (s.drawEffects ??= []).push({ side, token, absorbed, hpDamage: hp - f.hp });
  s.log = [
    ...s.log,
    `${side === "player" ? "自分" : "ボス"}：爆弾 #${token.id} が爆発（吸収${absorbed}・HP被害${hp - f.hp}）、抽選1枠消失`,
  ].slice(-60);
  checkResult(s);
}
// 予告は物理トークンを取り置くだけ。爆発はボスターン開始まで遅延する。
export function draw(s: Battle, side: Side, n: number, reserve = false) {
  const f = s[side],
    tokens: Mana[] = [];
  for (let i = 0; i < n && !s.result; i++) {
    ensureBag(s, side);
    const position = Math.floor(random(s) * f.bag.length);
    const color = f.bag.splice(position, 1)[0];
    const slot = f.bagSlots?.splice(position, 1)[0];
    const token: Mana = {
      id: s.nextId++,
      color,
      old: false,
      ...(!f.building && color !== "bomb" && color !== "white" ? {} : { slot }),
    };
    tokens.push(token);
    if (color === "bomb" && !reserve) explode(s, side, token);
  }
  return tokens;
}
export function reorganizationPreview(s: Battle) {
  const n = structuredClone(s),
    f = n[n.turn];
  ensureBag(n, n.turn);
  const indexes = f.bag.map((_, i) => i),
    candidates: { id: number; color: Mana["color"] }[] = [];
  for (let i = 0; i < 2 && indexes.length; i++) {
    const index = indexes.splice(Math.floor(random(n) * indexes.length), 1)[0];
    candidates.push({ id: f.bagSlots?.[index] ?? index, color: f.bag[index] });
  }
  return { state: n, candidates };
}
export function changeBag(
  s: Battle,
  side: Side,
  position: number,
  color: Mana["color"],
  permanent = false,
): BagChange {
  const f = s[side],
    before = f.bag[position],
    slot = f.bagSlots?.[position] ?? position;
  f.bag[position] = color;
  if (permanent && COLORS.includes(color as Color)) {
    f.refillBag ??= [
      ...(f.initialBag ??
        COLORS.flatMap((c) => Array<Color>(RULES.bag).fill(c))),
    ];
    f.refillBag[slot] = color as Color;
  }
  s.log = [
    ...s.log,
    `${side === "player" ? "自分" : "ボス"}：袋 #${slot + 1} ${before}→${color}${permanent ? "（補充構成にも反映）" : "（今回の袋のみ）"}`,
  ].slice(-60);
  return { side, slot, before, after: color, permanent };
}
type ManaCost = readonly (Color | "any")[];

// 固定色を先に満たせば、残りのトークンはanyへ割り当てられる。
// 指定順に意味を持たせず、物理IDの重複や存在しないIDもここで拒否する。
export function validPayment(
  mana: readonly Mana[],
  cost: ManaCost,
  ids: readonly number[],
  whiteColors: EffectChoice["whiteColors"] = {},
): boolean {
  if (ids.length !== cost.length || new Set(ids).size !== ids.length)
    return false;
  const selected: Mana[] = [];
  for (const id of ids) {
    const matches = mana.filter((m) => m.id === id);
    if (matches.length !== 1) return false;
    selected.push(matches[0]);
  }
  if (
    Object.entries(whiteColors).some(
      ([id, color]) =>
        !selected.some((m) => m.id === Number(id) && m.color === "white") ||
        !COLORS.includes(color),
    )
  )
    return false;
  if (
    selected.some(
      (m) => m.color === "bomb" || (m.color === "white" && !whiteColors[m.id]),
    )
  )
    return false;
  for (const color of COLORS) {
    if (
      selected.filter(
        (m) => (m.color === "white" ? whiteColors[m.id] : m.color) === color,
      ).length < cost.filter((c) => c === color).length
    )
      return false;
  }
  return true;
}

// 白の色指定は支払いごとの選択。元トークンの色や保存資格は変更しない。
export function* whitePayments(
  mana: readonly Mana[],
  cost: ManaCost,
  ids: readonly number[],
): Generator<Record<number, Color>> {
  const whites = mana.filter((m) => ids.includes(m.id) && m.color === "white");
  function* assign(
    i: number,
    choices: Record<number, Color>,
  ): Generator<Record<number, Color>> {
    if (i === whites.length) {
      if (validPayment(mana, cost, ids, choices)) yield choices;
      return;
    }
    for (const color of COLORS)
      yield* assign(i + 1, { ...choices, [whites[i].id]: color });
  }
  yield* assign(0, {});
}

// 組合せとして列挙するため、同じ支払い集合の順列は生成しない。
// 同色でもID・持ち越し期限が違えば、それぞれの候補として保持する。
export function* legalPayments(
  mana: readonly Mana[],
  cost: ManaCost,
): Generator<number[]> {
  function* choose(start: number, ids: number[]): Generator<number[]> {
    if (ids.length === cost.length) {
      if (
        mana.some((m) => ids.includes(m.id) && m.color === "white")
          ? !whitePayments(mana, cost, ids).next().done
          : validPayment(mana, cost, ids)
      )
        yield ids;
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
