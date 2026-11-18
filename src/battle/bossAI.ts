import { CARDS, COLORS, RULES } from "./rules";
import { canPlay, convert, endTurn, finishDrawing, play } from "./engine";
import type { Battle, Color } from "./types";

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
