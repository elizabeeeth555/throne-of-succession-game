import { CARDS, RULES } from "./rules";
import { draw, payment, validAmplifyPayment } from "./mana";
import type { Battle, Color, Fighter, Mana, Side } from "./types";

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
function note(s: Battle, message: string) {
  s.log = [...s.log, message].slice(-60);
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
  const amplified = f.amp;
  const bonus = amplified ? RULES.amplification : 0;
  // 元々ある効果だけを強化し、反撃上限やゼロの効果は増やさない。
  if (c.barrier > 0) f.barrier += c.barrier + bonus;
  f.counter += c.counter;
  if (c.damage > 0) {
    const absorbed = damage(enemy, c.damage + bonus);
    const reflected = Math.min(absorbed, enemy.counter);
    enemy.counter -= reflected;
    damage(f, reflected);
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
  a.amp = false;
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
  return Array.from({ length: RULES.draw }, (_, i) => tokens[i]);
}
