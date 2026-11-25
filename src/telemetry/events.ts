import {
  deckOf,
  COLORS,
  RULES,
  canPlay,
  type Battle,
  type Fighter,
  type Mana,
  type Side,
} from "../battle";

export const SCHEMA_VERSION = 1;
export const availableCards = (s: Battle) =>
  deckOf(s)
    .filter((_, i) => canPlay(s, i))
    .map((c) => c.id);
const actorState = (f: Fighter) => ({
  hp: f.hp,
  barrier: f.barrier,
  counter: f.counter,
  amp: f.amp,
  ...(f.deck ? { ignition: !!f.ignition } : {}),
  ...(f.building
    ? {
        amp_multiplier: f.ampMultiplier ?? null,
        amp_turns: f.ampTurns ?? 0,
        zanshin_pending: !!f.zanshinPending,
        zanshin_bonus: f.zanshinBonus ?? 0,
        parry_pending: !!f.parryPending,
        parry_triggered: !!f.parryTriggered,
        barrier_carry: !!f.barrierCarry,
      }
    : {}),
});
const publicBags = (s: Battle) =>
  Object.fromEntries(
    (["player", "boss"] as const).map((side) => [
      side,
      Object.fromEntries(
        (s.player.building || s.boss.building
          ? [...COLORS, "white", "bomb"]
          : COLORS).map((color) => [
          color,
          s[side].bag.filter((c) => c === color).length,
        ]),
      ),
    ]),
  );
export interface Payloads {
  battle_started: {
    build_id: string;
    rules: typeof RULES;
    cards: readonly import("../battle/rules").Card[];
    decks?: Record<Side, readonly import("../battle/rules").Card[]>;
    names?: Record<Side, string | undefined>;
    initial_bags: Record<Side, Record<string, number>>;
    seed: number;
    initial_hp: Record<Side, number>;
    started_at: string;
  };
  turn_started: {
    side: Side;
    round: number;
    drawn: Mana[];
    carried: Mana[];
    bags: ReturnType<typeof publicBags>;
    available_card_ids: string[];
    actor_state: ReturnType<typeof actorState>;
    boss_preview: Mana[];
    reserved: Mana[];
    additional: Mana[];
    bonus_drawn?: Mana[];
    draw_effects?: Battle["drawEffects"];
  };
  card_played: {
    side: Side;
    round: number;
    card_id: string;
    available_card_ids: string[];
    mana_before: Mana[];
    consumed: Mana[];
    effects?: Battle["lastAction"];
    changes: Record<
      Side,
      {
        before: ReturnType<typeof actorState>;
        after: ReturnType<typeof actorState>;
      }
    >;
  };
  turn_ended: {
    side: Side;
    round: number;
    saved: Mana[];
    discarded: Mana[];
    unused_card_ids: string[];
    available_card_ids: string[];
  };
  battle_finished: {
    result: NonNullable<Battle["result"]>;
    side: Side;
    final_hp: Record<Side, number>;
    rounds_elapsed: number;
    elapsed_ms: number | null;
    clock_valid: boolean;
    draw_effects?: Battle["drawEffects"];
  };
}
export type EventType = keyof Payloads;
export type DraftEvent = {
  [K in EventType]: { event_type: K; payload: Payloads[K] };
}[EventType];
export type TelemetryEvent = DraftEvent & {
  schema_version: 1;
  event_id: string;
  session_id: string;
  battle_id: string;
  sequence: number;
  occurred_at: string;
};
export interface BattleRecord {
  schema_version: 1;
  battle_id: string;
  session_id: string;
  events: TelemetryEvent[];
  issues: string[];
}

function turnStarted(s: Battle): DraftEvent {
  const f = s[s.turn];
  return {
    event_type: "turn_started",
    payload: {
      side: s.turn,
      round: s.round,
      drawn: f.drawn,
      carried: f.mana.filter((m) => m.old),
      bags: publicBags(s),
      available_card_ids: availableCards(s),
      actor_state: actorState(f),
      boss_preview: s.turn === "player" ? s.boss.drawn : [],
      reserved: s.turn === "boss" ? f.drawn.slice(0, 1) : [],
      additional: s.turn === "boss" ? f.drawn.slice(1, 3) : [],
      ...(f.bonusDrawCount ? { bonus_drawn: f.drawn.slice(3) } : {}),
      ...(s.drawEffects?.length ? { draw_effects: s.drawEffects } : {}),
    },
  };
}
export function initialEvents(
  s: Battle,
  seed: number,
  build: string,
  at: string,
): DraftEvent[] {
  const bag = Object.fromEntries(COLORS.map((c) => [c, RULES.bag]));
  return [
    {
      event_type: "battle_started",
      payload: {
        build_id: build,
        rules: RULES,
        cards: deckOf(s, "player"),
        ...(s.player.deck || s.boss.deck
          ? {
              decks: { player: deckOf(s, "player"), boss: deckOf(s, "boss") },
              names: { player: s.player.name, boss: s.boss.name },
            }
          : {}),
        initial_bags: {
          player: s.player.initialBag
            ? Object.fromEntries(
                COLORS.map((c) => [
                  c,
                  s.player.initialBag!.filter((x) => x === c).length,
                ]),
              )
            : bag,
          boss: s.boss.initialBag
            ? Object.fromEntries(
                COLORS.map((c) => [
                  c,
                  s.boss.initialBag!.filter((x) => x === c).length,
                ]),
              )
            : bag,
        },
        seed,
        initial_hp: { player: RULES.hp, boss: RULES.hp },
        started_at: at,
      },
    },
    turnStarted(s),
  ];
}
// コアの候補探索は呼ばない。採用済みの前後差分から、成功した1操作だけを解釈する。
export function transitionEvents(
  before: Battle,
  after: Battle,
  elapsed: number | null,
): DraftEvent[] {
  if (before === after) return [];
  const events: DraftEvent[] = [];
  const side = before.turn;
  const a = before[side],
    b = after[side];
  if (after.turn !== side) {
    events.push({
      event_type: "turn_ended",
      payload: {
        side,
        round: before.round,
        saved: b.pool,
        discarded: a.mana.filter((m) => !b.pool.some((p) => p.id === m.id)),
        unused_card_ids: deckOf(before, side)
          .filter((_, i) => !a.used.includes(i))
          .map((c) => c.id),
        available_card_ids: availableCards(before),
      },
    });
  } else {
    const used = b.used.find((i) => !a.used.includes(i));
    if (used !== undefined)
      events.push({
        event_type: "card_played",
        payload: {
          side,
          round: before.round,
          card_id: deckOf(before, side)[used].id,
          available_card_ids: availableCards(before),
          mana_before: a.mana,
          consumed:
            after.lastAction?.paid ??
            a.mana.filter((m) => !b.mana.some((p) => p.id === m.id)),
          ...(a.deck ? { effects: after.lastAction } : {}),
          changes: {
            player: {
              before: actorState(before.player),
              after: actorState(after.player),
            },
            boss: {
              before: actorState(before.boss),
              after: actorState(after.boss),
            },
          },
        },
      });
  }
  if (!before.result && after.result)
    events.push({
      event_type: "battle_finished",
      payload: {
        result: after.result,
        side: after.turn,
        ...(after.drawEffects?.length
          ? { draw_effects: after.drawEffects }
          : {}),
        final_hp: { player: after.player.hp, boss: after.boss.hp },
        rounds_elapsed: after.round,
        elapsed_ms: elapsed,
        clock_valid: elapsed !== null,
      },
    });
  else if (
    after.phase === "acting" &&
    (before.turn !== after.turn || before.phase !== "acting")
  )
    events.push(turnStarted(after));
  return structuredClone(events);
}
