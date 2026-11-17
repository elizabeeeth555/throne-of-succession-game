export type Color = "red" | "blue" | "yellow";
export type Side = "player" | "boss";
export const COLORS: Color[] = ["red", "blue", "yellow"];
export const RULES = { hp: 30, bag: 3, draw: 3, pool: 2, conversions: 2 };
export const CARDS = [
  { name: "斬撃", cost: ["red"], damage: 4, barrier: 0, counter: 0, icon: "⚔" },
  {
    name: "重撃",
    cost: ["red", "red"],
    damage: 9,
    barrier: 0,
    counter: 0,
    icon: "✹",
  },
  {
    name: "結界",
    cost: ["blue"],
    damage: 0,
    barrier: 6,
    counter: 0,
    icon: "⬡",
  },
  {
    name: "増幅",
    cost: ["yellow"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "⇈",
  },
  {
    name: "返礼",
    cost: ["red", "blue"],
    damage: 0,
    barrier: 4,
    counter: 6,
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
  const colors = f.mana.map((m) => m.color);
  return c.cost.every((color) => {
    const i = colors.indexOf(color);
    if (i < 0) return false;
    colors.splice(i, 1);
    return true;
  });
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
export function play(s: Battle, index: number): Battle {
  if (!canPlay(s, index)) return s;
  const n = copy(s),
    f = n[n.turn],
    enemy = n[opponent(n.turn)],
    c = CARDS[index];
  // Expiring carried mana is always spent before fresh mana of the same color.
  for (const color of c.cost) {
    const old = f.mana.findIndex((m) => m.color === color && m.old);
    const i = old >= 0 ? old : f.mana.findIndex((m) => m.color === color);
    f.mana.splice(i, 1);
  }
  f.used.push(index);
  const scale = f.amp ? 1.5 : 1;
  f.amp = false;
  if (index === 3) f.amp = true;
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
export function bossStep(s: Battle): Battle {
  if (s.turn !== "boss" || s.result) return s;
  if (s.phase === "drawing") return finishDrawing(s);
  const candidates = sequences(s);
  const score = (a: Battle) =>
    a.result === "boss"
      ? 10000
      : (s.player.hp - a.player.hp) * 10 +
        (s.player.barrier - a.player.barrier) * 3 +
        (a.boss.barrier - s.boss.barrier) * (s.boss.hp <= 15 ? 2 : 0.5) +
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
  if (s.boss.conversions)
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
    s.boss.hp <= 15 ? ["blue", "red", "yellow"] : ["red", "yellow", "blue"];
  const ids = s.boss.mana
    .filter((m) => !m.old)
    .sort((a, b) => priority.indexOf(a.color) - priority.indexOf(b.color))
    .slice(0, RULES.pool)
    .map((m) => m.id);
  return endTurn(s, ids);
}
