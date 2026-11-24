import { CARDS, RULES, type Card } from "./rules";
import { draw, payment, validPayment } from "./mana";
import type { Battle, Color, Fighter, Mana, Side, EffectChoice } from "./types";

const fighter = (): Fighter => ({
  hp: RULES.hp,
  barrier: 0,
  barrierCarry: false,
  counter: 0,
  counterIgnoresBarrier: false,
  amp: false,
  bag: [],
  mana: [],
  pool: [],
  used: [],
  conversions: RULES.conversions,
  drawn: [],
});
const copy = (s: Battle): Battle => structuredClone(s);
const opponent = (side: Side): Side => (side === "player" ? "boss" : "player");
function note(s: Battle, message: string) {
  s.log = [...s.log, message].slice(-60);
}
function begin(s: Battle, side: Side) {
  const f = s[side];
  // 相手ターン終了と同時に始まる自ターンで1回だけ消費する。0でも権利は残さない。
  if (!f.barrierCarry) f.barrier = 0;
  else if (f.barrier > 0)
    note(
      s,
      `${side === "player" ? "自分" : "ボス"}：展延でバリア${f.barrier}を持ち越し`,
    );
  f.barrierCarry = false;
  f.counter = 0;
  f.counterIgnoresBarrier = false;
  f.amp = false;
  f.ignition = false;
  f.used = [];
  f.mana = f.pool.map((m) => ({ ...m, old: true }));
  f.pool = [];
  s.turn = side;
  if (side === "player") {
    s.round++;
    f.drawn = draw(s, side, RULES.draw);
    f.mana.push(...f.drawn);
    s.boss.drawn = draw(s, "boss", 1);
    note(s, `第${s.round}ターン：ボスの次回マナ1個を確定`);
  } else {
    s.phase = "drawing";
    f.drawn.push(...draw(s, side, RULES.draw - 1));
    f.mana.push(...f.drawn);
    note(s, "ボス：残り2個を抽選、3個が確定");
  }
}
export function createBattle(
  seed = Date.now(),
  config?: Partial<
    Record<Side, { deck: readonly Card[]; initialBag: Color[]; name: string }>
  >,
): Battle {
  const s: Battle = {
    player: fighter(),
    boss: fighter(),
    turn: "player",
    round: 0,
    phase: "acting",
    result: null,
    log: [],
    seed: seed >>> 0,
    nextId: 1,
  };
  for (const side of ["player", "boss"] as const)
    Object.assign(s[side], structuredClone(config?.[side] ?? {}));
  begin(s, "player");
  return s;
}
export function canPlay(s: Battle, index: number) {
  const f = s[s.turn],
    c = deckOf(s, s.turn)[index];
  if (!c || s.result || s.phase !== "acting" || f.used.includes(index))
    return false;
  if (c.id === "tune" && f.mana.length < 2) return false;
  // 異種反撃の同時解決順は未採用。既存待機を混同・上書きする操作は受理しない。
  // 現行の固定デッキは反撃カードが1枚なので、この保護で操作は変わらない。
  if (
    c.counter > 0 &&
    f.counter > 0 &&
    !!c.counterIgnoresBarrier !== !!f.counterIgnoresBarrier
  )
    return false;
  return payment(f.mana, c.cost) !== undefined;
}
function damage(f: Fighter, amount: number) {
  const absorbed = Math.min(f.barrier, amount);
  f.barrier -= absorbed;
  f.hp = Math.max(0, f.hp - (amount - absorbed));
  return absorbed;
}
function result(s: Battle) {
  if (!s.player.hp && !s.boss.hp) s.result = "draw";
  else if (!s.player.hp) s.result = "boss";
  else if (!s.boss.hp) s.result = "player";
}
export function play(
  s: Battle,
  index: number,
  selectedMana?: readonly number[],
  options: EffectChoice = {},
): Battle {
  if (!canPlay(s, index)) return s;
  const card = deckOf(s, s.turn)[index];
  const actor = s[s.turn];
  if (
    (card.id === "amplify" || card.id === "branch") &&
    s.turn === "player" &&
    selectedMana === undefined
  )
    return s;
  if (
    selectedMana !== undefined &&
    !validPayment(actor.mana, card.cost, selectedMana)
  )
    return s;
  const ids = selectedMana ?? payment(actor.mana, card.cost)!;
  const paid = ids.map((id) => actor.mana.find((m) => m.id === id)!);
  const foe = s[opponent(s.turn)];
  const red = paid.filter((m) => m.color === "red");
  if (
    options.returnId !== undefined &&
    (!actor.ignition || !red.some((m) => m.id === options.returnId))
  )
    return s;
  if (actor.ignition && red.length > 1 && options.returnId === undefined)
    return s;
  if (
    card.id === "tune" &&
    (!actor.mana.some(
      (m) =>
        m.id === options.targetId &&
        !ids.includes(m.id) &&
        m.color !== options.color,
    ) ||
      !["red", "blue", "yellow"].includes(options.color!))
  )
    return s;
  if (
    card.id === "deprive" &&
    foe.pool.length &&
    !foe.pool.some((m) => m.id === options.targetId)
  )
    return s;
  if (
    card.id === "deprive" &&
    !foe.pool.length &&
    options.targetId !== undefined
  )
    return s;
  if (options.targetId !== undefined && !["tune", "deprive"].includes(card.id))
    return s;
  if (options.color !== undefined && card.id !== "tune") return s;
  const n = copy(s),
    f = n[n.turn],
    enemy = n[opponent(n.turn)],
    c = deckOf(s, s.turn)[index];
  f.mana = f.mana.filter((m) => !ids.includes(m.id));
  f.used.push(index);
  const amplified = f.amp;
  const bonus = amplified ? RULES.amplification : 0;
  let baseDamage: number = c.damage,
    baseBarrier: number = c.barrier;
  const returned: Mana[] = [],
    added: Mana[] = [],
    destroyed: Mana[] = [];
  if (c.id === "barrierRelease") {
    baseDamage = f.barrier;
    f.barrier = 0;
    note(
      n,
      `${n.turn === "player" ? "自分" : "ボス"}：バリア${baseDamage}を全消費、基礎ダメージ${baseDamage}`,
    );
  }
  if (c.id === "barrierExtension") f.barrierCarry = true;
  if (c.id === "branch") {
    const any = paid.find((m) => m.color !== "yellow")?.color ?? "yellow";
    baseDamage = any === "red" ? 9 : any === "yellow" ? 4 : 0;
    baseBarrier = any === "blue" ? 9 : any === "yellow" ? 4 : 0;
    if (any === "yellow") {
      added.push(...draw(n, n.turn, 1));
      f.mana.push(...added);
      f.drawn.push(...added);
    }
  }
  if (c.id === "deprive") {
    if (enemy.pool.length) {
      destroyed.push(...enemy.pool.filter((m) => m.id === options.targetId));
      enemy.pool = enemy.pool.filter((m) => m.id !== options.targetId);
    } else baseBarrier = 4;
  }
  if (c.id === "tune") {
    const target = f.mana.find((m) => m.id === options.targetId)!;
    target.color = options.color!;
    // 色だけを変え、元の保存資格は維持する。抽選は全選択の検証後に確定する。
    delete target.tuned;
    added.push(...draw(n, n.turn, 1));
    f.mana.push(...added);
    f.drawn.push(...added);
  }
  if (f.ignition && red.length) {
    const token = {
      ...red.find((m) => m.id === (options.returnId ?? red[0].id))!,
    };
    delete token.tuned;
    returned.push(token);
    f.mana.push(token);
  }
  f.ignition = c.id === "ignite";
  n.lastAction = {
    paid,
    returned,
    drawn: added,
    destroyed,
    options: { ...options },
  };
  // 元々ある効果だけを強化し、反撃上限やゼロの効果は増やさない。
  if (baseBarrier > 0) f.barrier += baseBarrier + bonus;
  if (c.counter > 0) {
    f.counter += c.counter;
    f.counterIgnoresBarrier = !!c.counterIgnoresBarrier;
  }
  if (baseDamage > 0) {
    const absorbed = damage(enemy, baseDamage + bonus);
    const reflected = Math.min(absorbed, enemy.counter);
    enemy.counter -= reflected;
    // 発動時に確定した属性を使う。反撃を通常攻撃の解決へ戻さず、再反撃させない。
    if (enemy.counterIgnoresBarrier) f.hp = Math.max(0, f.hp - reflected);
    else damage(f, reflected);
    if (enemy.counter === 0) enemy.counterIgnoresBarrier = false;
    note(n, `吸収 ${absorbed} / 反撃 ${reflected}`);
  }
  f.amp = c.id === "amplify";
  note(
    n,
    `${n.turn === "player" ? "自分" : "ボス"}：${c.name}${amplified ? "（増幅）" : ""}`,
  );
  result(n);
  return n;
}
export function convert(s: Battle, id: number, color: Color): Battle {
  const f = s[s.turn],
    m = f.mana.find((m) => m.id === id);
  if (
    !RULES.conversionEnabled ||
    s.result ||
    s.phase !== "acting" ||
    !m ||
    m.color === color ||
    !f.conversions
  )
    return s;
  const n = copy(s);
  n[n.turn].mana.find((m) => m.id === id)!.color = color;
  n[n.turn].conversions--;
  note(n, `${s.turn === "player" ? "自分" : "ボス"}：マナ変換`);
  return n;
}
// Only fresh, explicitly selected tokens survive. Old tokens can never be saved again.
export function endTurn(s: Battle, ids: number[]): Battle {
  if (s.result || s.phase !== "acting") return s;
  const f = s[s.turn];
  if (
    ids.length > RULES.pool ||
    new Set(ids).size !== ids.length ||
    ids.some((id) => !f.mana.some((m) => m.id === id && !m.old))
  )
    return s;
  const n = copy(s),
    a = n[n.turn];
  a.pool = a.mana.filter((m) => ids.includes(m.id));
  a.mana = [];
  if (!a.deck) a.amp = false;
  a.ignition = false;
  a.pool.forEach((m) => {
    delete m.tuned;
  });
  begin(n, opponent(n.turn));
  return n;
}
export function finishDrawing(s: Battle): Battle {
  return s.phase === "drawing" ? { ...s, phase: "acting" } : s;
}
// Preview uses the reserved token; active turns use live tokens, never draw history.
export function bossManaSlots(s: Battle): (Mana | undefined)[] {
  const tokens =
    s.turn === "player" ? s.boss.drawn : s.boss.mana.filter((m) => !m.old);
  return Array.from(
    { length: Math.max(RULES.draw, tokens.length) },
    (_, i) => tokens[i],
  );
}

export function deckOf(s: Battle, side: Side = s.turn): readonly Card[] {
  return s[side].deck ?? CARDS;
}
