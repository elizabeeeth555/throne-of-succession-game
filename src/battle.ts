export type Color = "red" | "blue" | "yellow";
export type Side = "player" | "boss";
export const COLORS: Color[] = ["red", "blue", "yellow"];
export const RULES = {
  hp: 40,
  bag: 3,
  draw: 3,
  pool: 2,
  conversions: 2,
  conversionEnabled: false,
  amplification: 2,
};
export const CARDS = [
  {
    id: "slash",
    name: "斬撃",
    cost: ["red"],
    damage: 4,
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
export interface Mana {
  id: number;
  color: Color;
  old: boolean;
}
export interface Fighter {
  hp: number;
  barrier: number;
  counter: number;
  amp: boolean;
  bag: Color[];
  mana: Mana[];
  pool: Mana[];
  used: number[];
  conversions: number;
  drawn: Mana[];
}
export interface Battle {
  player: Fighter;
  boss: Fighter;
  turn: Side;
  round: number;
  phase: "acting" | "drawing";
  result: Side | "draw" | null;
  log: string[];
  seed: number;
  nextId: number;
}
const fighter = (): Fighter => ({
  hp: RULES.hp,
  barrier: 0,
  counter: 0,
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
function random(s: Battle) {
  s.seed = (Math.imul(s.seed, 1664525) + 1013904223) >>> 0;
  return s.seed / 4294967296;
}
function note(s: Battle, message: string) {
  s.log = [...s.log, message].slice(-60);
}
// Draws remove physical tokens. An empty bag stays empty until the next draw.
function draw(s: Battle, side: Side, n: number) {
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
function begin(s: Battle, side: Side) {
  const f = s[side];
  f.barrier = 0;
  f.counter = 0;
  f.amp = false;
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
export function createBattle(seed = Date.now()): Battle {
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
  begin(s, "player");
  return s;
}
export function canPlay(s: Battle, index: number) {
  const f = s[s.turn],
    c = CARDS[index];
  if (!c || s.result || s.phase !== "acting" || f.used.includes(index))
    return false;
  return payment(f.mana, c.cost) !== undefined;
}
// Enumerate tiny payments and choose the one spending most expiring tokens.
// The same planner validates and executes costs, so wildcard mana cannot be reused.
function payment(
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
export function play(
  s: Battle,
  index: number,
  selectedMana?: readonly number[],
): Battle {
  if (!canPlay(s, index)) return s;
  const n = copy(s),
    f = n[n.turn],
    enemy = n[opponent(n.turn)],
    c = CARDS[index];
  // Player amplification must explicitly name its physical tokens. AI keeps auto payment.
  if (
    c.id === "amplify" &&
    s.turn === "player" &&
    (!selectedMana || !validAmplifyPayment(s, selectedMana))
  )
    return s;
  const ids =
    c.id === "amplify" && s.turn === "player"
      ? selectedMana!
      : payment(f.mana, c.cost)!;
  f.mana = f.mana.filter((m) => !ids.includes(m.id));
  f.used.push(index);
  const scale = f.amp ? RULES.amplification : 1;
  f.amp = false;
  if (c.id === "amplify") f.amp = true;
  f.barrier += Math.floor(c.barrier * scale);
  f.counter += Math.floor(c.counter * scale);
  if (c.damage) {
    const absorbed = damage(enemy, Math.floor(c.damage * scale));
    const reflected = Math.min(absorbed, enemy.counter);
    enemy.counter -= reflected;
    damage(f, reflected);
    note(n, `吸収 ${absorbed} / 反撃 ${reflected}`);
  }
  note(
    n,
    `${n.turn === "player" ? "自分" : "ボス"}：${c.name}${scale > 1 ? "（増幅）" : ""}`,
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
  a.amp = false;
  begin(n, opponent(n.turn));
  return n;
}
export function finishDrawing(s: Battle): Battle {
  return s.phase === "drawing" ? { ...s, phase: "acting" } : s;
}
// Explore only this turn's legal card sequences; no future draws or barrier avoidance.
function sequences(s: Battle): Battle[] {
  const states = [s];
  for (let i = 0; i < CARDS.length; i++)
    if (canPlay(s, i)) states.push(...sequences(play(s, i)));
  return states;
}
// Current-turn search only: at most five cards and the remaining two conversions.
// Memoization merges equivalent color/expiry states; prefer wins with fewer conversions.
function winningStep(s: Battle): Battle | undefined {
  const seen = new Set<string>();
  let best: { first: Battle; spent: number } | undefined;
  function visit(a: Battle, first?: Battle) {
    const spent = s.boss.conversions - a.boss.conversions;
    if (best && spent >= best.spent) return;
    if (a.result) {
      if (a.result === "boss" && first) best = { first, spent };
      return;
    }
    const key = JSON.stringify([
      a.player.hp,
      a.player.barrier,
      a.player.counter,
      a.boss.hp,
      a.boss.barrier,
      a.boss.counter,
      a.boss.amp,
      [...a.boss.used].sort(),
      a.boss.conversions,
      a.boss.mana.map((m) => `${m.color}:${m.old}`).sort(),
    ]);
    if (seen.has(key)) return;
    seen.add(key);
    if (RULES.conversionEnabled && a.boss.conversions)
      for (const m of a.boss.mana)
        for (const color of COLORS) {
          const n = convert(a, m.id, color);
          if (n !== a) visit(n, first ?? n);
        }
    for (let i = 0; i < CARDS.length; i++)
      if (canPlay(a, i)) {
        const n = play(a, i);
        visit(n, first ?? n);
      }
  }
  visit(s);
  return best?.first;
}
// Preview uses the reserved token; active turns use live tokens, never draw history.
export function bossManaSlots(s: Battle): (Mana | undefined)[] {
  const tokens =
    s.turn === "player" ? s.boss.drawn : s.boss.mana.filter((m) => !m.old);
  return Array.from({ length: RULES.draw }, (_, i) => tokens[i]);
}
export function bossStep(s: Battle): Battle {
  if (s.turn !== "boss" || s.result) return s;
  if (s.phase === "drawing") return finishDrawing(s);
  const winning = winningStep(s);
  if (winning) return winning;
  const candidates = sequences(s);
  const score = (a: Battle) =>
    a.result === "boss"
      ? 10000
      : (s.player.hp - a.player.hp) * 10 +
        (s.player.barrier - a.player.barrier) * 3 +
        (a.boss.barrier - s.boss.barrier) *
          (s.boss.hp <= RULES.hp / 2 ? 2 : 0.5) +
        a.boss.mana.length * 0.1;
  candidates.sort((a, b) => score(b) - score(a));
  const best = candidates[0];
  if (best !== s) {
    const first = best.boss.used.find((i) => !s.boss.used.includes(i));
    if (first !== undefined) return play(s, first);
  }
  // Convert only when it unlocks a previously unavailable card with a useful sequence.
  let conversion: Battle | undefined;
  let value = score(s);
  if (RULES.conversionEnabled && s.boss.conversions)
    for (const m of s.boss.mana)
      for (const color of COLORS) {
        const n = convert(s, m.id, color);
        if (n === s) continue;
        const unlocked = CARDS.some((_, i) => !canPlay(s, i) && canPlay(n, i));
        if (!unlocked) continue;
        const v = Math.max(...sequences(n).map(score));
        if (v > value + 0.2) {
          value = v;
          conversion = n;
        }
      }
  if (conversion) return conversion;
  const priority: Color[] =
    s.boss.hp <= RULES.hp / 2
      ? ["blue", "red", "yellow"]
      : ["red", "yellow", "blue"];
  const ids = s.boss.mana
    .filter((m) => !m.old)
    .sort((a, b) => priority.indexOf(a.color) - priority.indexOf(b.color))
    .slice(0, RULES.pool)
    .map((m) => m.id);
  return endTurn(s, ids);
}
