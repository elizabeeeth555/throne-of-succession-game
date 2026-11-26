import { CARDS, COLORS, RULES, type Card } from "./rules";
import {
  draw,
  payment,
  validPayment,
  changeBag,
  ensureBag,
  explode,
  random,
  reorganizationPreview,
  bombRules,
  unresolvedBombs,
} from "./mana";
import { checkResult as result, damage } from "./combat";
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
  const bonusDraw = f.parryPending && f.parryTriggered ? 1 : 0;
  if (f.building) {
    f.zanshinBonus = f.zanshinPending ? f.counter : 0;
    f.zanshinPending = false;
    f.parryPending = false;
    f.parryTriggered = false;
    f.bonusDrawCount = bonusDraw;
    f.directHit = false;
  }
  if (s.player.building || s.boss.building) s.drawEffects = [];
  f.counter = 0;
  f.counterIgnoresBarrier = false;
  if (!f.ampMultiplier || !f.ampTurns) {
    f.amp = false;
    f.ampMultiplier = undefined;
  }
  f.ignition = false;
  f.used = [];
  f.mana = f.pool.map((m) => ({ ...m, old: true }));
  f.pool = [];
  s.turn = side;
  if (side === "player") {
    s.round++;
    f.drawn = draw(s, side, RULES.draw);
    f.mana.push(...f.drawn.filter((m) => m.color !== "bomb"));
    if (!s.result && bonusDraw) {
      const extra = draw(s, side, bonusDraw);
      f.drawn.push(...extra);
      f.mana.push(...extra.filter((m) => m.color !== "bomb"));
    }
    if (!s.result) s.boss.drawn = draw(s, "boss", 1, true);
    note(
      s,
      s.result
        ? "抽選中の爆発で戦闘終了"
        : `第${s.round}ターン：ボスの次回マナ1個を確定`,
    );
  } else {
    s.phase = "drawing";
    const reserved = f.drawn[0];
    if (reserved?.color === "bomb") explode(s, side, reserved);
    f.drawn.push(...draw(s, side, RULES.draw - 1));
    if (!s.result && bonusDraw) f.drawn.push(...draw(s, side, bonusDraw));
    f.mana.push(...f.drawn.filter((m) => m.color !== "bomb"));
    note(
      s,
      s.result
        ? "ボス：抽選中の爆発で戦闘終了"
        : "ボス：残り2個を抽選、3個が確定",
    );
  }
}
export function createBattle(
  seed = Date.now(),
  config?: Partial<
    Record<
      Side,
      {
        deck: readonly Card[];
        initialBag: Color[];
        name: string;
        building?: boolean;
      }
    >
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
  for (const side of ["player", "boss"] as const) {
    Object.assign(s[side], structuredClone(config?.[side] ?? {}));
    const f = s[side];
    if (f.building) {
      if (
        !f.deck ||
        f.deck.length !== 5 ||
        new Set(f.deck.map((c) => c.id)).size !== 5
      )
        throw Error("構築デッキは重複のない5枚が必要です");
      f.refillBag = [
        ...(f.initialBag ??
          COLORS.flatMap((c) => Array<Color>(RULES.bag).fill(c))),
      ];
    }
  }
  begin(s, "player");
  return s;
}
export function canPlay(s: Battle, index: number) {
  const f = s[s.turn],
    c = deckOf(s, s.turn)[index];
  if (!c || s.result || s.phase !== "acting" || f.used.includes(index))
    return false;
  if (c.id === "tune" && f.mana.length < 2) return false;
  if (c.ampMultiplier && f.amp) return false;
  if (c.id === "zanshin" && f.counter <= 0) return false;
  if (
    c.id === "tricolor" &&
    !COLORS.every((color) =>
      f.used.some((i) => {
        const used = deckOf(s)[i];
        return used && used.cost.length === 1 && used.cost[0] === color;
      }),
    )
  )
    return false;
  if (c.id === "bombard") {
    const enemy = s[opponent(s.turn)];
    if (
      !enemy.bag.some((color) => color !== "bomb") ||
      unresolvedBombs(s, opponent(s.turn)) >= bombRules(s).limit
    )
      return false;
  }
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
  const ids = selectedMana ?? payment(actor.mana, card.cost)!;
  if (!validPayment(actor.mana, card.cost, ids, options.whiteColors)) return s;
  const paid = ids.map((id) => actor.mana.find((m) => m.id === id)!);
  const foe = s[opponent(s.turn)];
  const effective = (m: Mana) =>
    m.color === "white" ? options.whiteColors![m.id] : m.color;
  const red = paid.filter((m) => effective(m) === "red");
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
  if (
    options.targetId !== undefined &&
    !["tune", "deprive", "reorganize"].includes(card.id)
  )
    return s;
  if (options.color !== undefined && !["tune", "reorganize"].includes(card.id))
    return s;
  const preview =
    card.id === "reorganize" ? reorganizationPreview(s) : undefined;
  if (
    preview &&
    (!COLORS.includes(options.color!) ||
      !preview.candidates.some(
        (m) => m.id === options.targetId && m.color !== options.color,
      ))
  )
    return s;
  const n = preview?.state ?? copy(s),
    f = n[n.turn],
    enemy = n[opponent(n.turn)],
    c = deckOf(s, s.turn)[index];
  for (const token of paid.filter((m) => m.color === "white"))
    note(n, `白 #${token.id} を ${options.whiteColors![token.id]} として支払い`);
  f.mana = f.mana.filter((m) => !ids.includes(m.id));
  f.used.push(index);
  const amplified = f.amp;
  const multiplying = amplified && !!f.ampMultiplier;
  const bonus = amplified && !multiplying ? RULES.amplification : 0;
  if (n.player.building || n.boss.building || n.drawEffects) n.drawEffects = [];
  const bagChanges: import("./types").BagChange[] = [];
  let baseDamage: number = c.damage,
    baseBarrier: number = c.barrier;
  const returned: Mana[] = [],
    added: Mana[] = [],
    destroyed: Mana[] = [];
  if (c.id === "chainSlash" && f.directHit) baseDamage = 7;
  if (c.id === "finisher") baseDamage = c.damage + (f.used.length - 1) * 4;
  if (c.id === "shieldStrike") {
    baseDamage = Math.min(10, c.damage + Math.floor(f.barrier / 2));
    f.barrier = Math.max(0, f.barrier - 2);
  }
  if (c.id === "zanshin") f.zanshinPending = true;
  if (c.id === "parry") {
    f.parryPending = true;
    f.parryTriggered = false;
  }
  if (c.id === "reorganize") {
    note(
      n,
      `再編候補：${preview!.candidates.map((m) => `袋#${m.id + 1} ${m.color}`).join("／")}`,
    );
    const position = f.bagSlots!.indexOf(options.targetId!);
    bagChanges.push(changeBag(n, n.turn, position, options.color!, true));
  }
  if (c.id === "bombard") {
    const positions = enemy.bag
      .map((color, i) => (color !== "bomb" ? i : -1))
      .filter((i) => i >= 0);
    const position = positions[Math.floor(random(n) * positions.length)];
    bagChanges.push(changeBag(n, opponent(n.turn), position, "bomb"));
  }
  if (c.id === "barrierRelease") {
    baseDamage = c.damage + f.barrier;
    const spent = f.barrier;
    f.barrier = 0;
    note(
      n,
      `${n.turn === "player" ? "自分" : "ボス"}：バリア${spent}を全消費、基礎ダメージ${baseDamage}`,
    );
  }
  if (c.id === "barrierExtension") f.barrierCarry = true;
  if (c.id === "branch") {
    const any =
      paid.map(effective).find((color) => color !== "yellow") ?? "yellow";
    const redDamage = f.building ? 8 : 9;
    const blueBarrier = f.building ? 7 : 9;
    const yellowBarrier = f.building ? 3 : 4;
    baseDamage = any === "red" ? redDamage : any === "yellow" ? 4 : 0;
    baseBarrier = any === "blue" ? blueBarrier : any === "yellow" ? yellowBarrier : 0;
    if (any === "yellow") {
      added.push(...draw(n, n.turn, 1));
      f.mana.push(...added.filter((m) => m.color !== "bomb"));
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
    f.mana.push(...added.filter((m) => m.color !== "bomb"));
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
    options: options.whiteColors ? structuredClone(options) : { ...options },
  };
  // 元々ある効果だけを強化し、反撃上限やゼロの効果は増やさない。
  // 追加抽選で爆発して決着した場合は、それ以降の効果解決を進めない。
  if (!n.result && baseBarrier > 0) f.barrier += baseBarrier + bonus;
  if (!n.result && c.counter > 0) {
    f.counter += c.counter;
    f.counterIgnoresBarrier = !!c.counterIgnoresBarrier;
  }
  if (!n.result && baseDamage > 0) {
    const amount =
      (multiplying
        ? Math.floor(baseDamage * f.ampMultiplier!)
        : baseDamage + bonus) + (f.zanshinBonus ?? 0);
    f.zanshinBonus = 0;
    const hpBefore = enemy.hp,
      barrierBefore = enemy.barrier;
    const absorbed = damage(enemy, amount);
    if (f.building && (enemy.hp < hpBefore || enemy.barrier < barrierBefore))
      f.directHit = true;
    if (absorbed > 0 && enemy.parryPending) enemy.parryTriggered = true;
    const reflected = Math.min(absorbed, enemy.counter);
    enemy.counter -= reflected;
    // 発動時に確定した属性を使う。反撃を通常攻撃の解決へ戻さず、再反撃させない。
    if (enemy.counterIgnoresBarrier) f.hp = Math.max(0, f.hp - reflected);
    else damage(f, reflected);
    if (enemy.counter === 0) enemy.counterIgnoresBarrier = false;
    note(n, `吸収 ${absorbed} / 反撃 ${reflected}`);
  }
  result(n);
  if (!n.result && c.id === "tricolor") {
    ensureBag(n, n.turn);
    const positions = f.bag
      .map((color, i) => (COLORS.includes(color as Color) ? i : -1))
      .filter((i) => i >= 0);
    if (positions.length)
      bagChanges.push(
        changeBag(
          n,
          n.turn,
          positions[Math.floor(random(n) * positions.length)],
          "white",
        ),
      );
  }
  if (c.id === "amplify") {
    f.amp = true;
    f.ampMultiplier = c.ampMultiplier;
    f.ampTurns = c.ampMultiplier ? 2 : undefined;
  } else if (!multiplying || baseDamage > 0) {
    f.amp = false;
    f.ampMultiplier = undefined;
    f.ampTurns = undefined;
  }
  if (preview) n.lastAction!.offeredBag = structuredClone(preview.candidates);
  if (bagChanges.length) n.lastAction!.bagChanges = bagChanges;
  if (n.drawEffects?.length) n.lastAction!.bombs = n.drawEffects;
  note(
    n,
    `${n.turn === "player" ? "自分" : "ボス"}：${c.name}${amplified && (!multiplying || baseDamage > 0) ? "（増幅）" : ""}`,
  );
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
  if (a.ampMultiplier && a.ampTurns) {
    a.ampTurns--;
    if (!a.ampTurns) {
      a.amp = false;
      a.ampMultiplier = undefined;
    }
  }
  if (a.building) a.zanshinBonus = 0;
  a.ignition = false;
  a.pool.forEach((m) => {
    delete m.tuned;
  });
  begin(n, opponent(n.turn));
  return n;
}
export function finishDrawing(s: Battle): Battle {
  return !s.result && s.phase === "drawing" ? { ...s, phase: "acting" } : s;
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
