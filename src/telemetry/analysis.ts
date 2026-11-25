import type { BattleRecord, TelemetryEvent } from "./events";
import type { ExportBundle } from "./storage";
import { validateRecord } from "./validation";
import type { Side } from "../battle";
const rate = (numerator: number, denominator: number) => ({
  numerator,
  denominator,
  rate: denominator ? numerator / denominator : null,
});
interface Turn {
  start: Extract<TelemetryEvent, { event_type: "turn_started" }>;
  available: Set<string>;
  used: Set<string>;
  ended?: Extract<TelemetryEvent, { event_type: "turn_ended" }>;
  finished: boolean;
  consumed: Set<number>;
  newDrawn: number;
}
export function analyze(bundle: ExportBundle, completedOnly = false) {
  const groups = new Map<
    string,
    { build_id: string; rules_key: string; records: BattleRecord[] }
  >();
  let invalid = bundle.corrupt_records.length,
    incomplete = 0;
  const duplicateBattles = new Set<string>(),
    eventOwners = new Map<string, string>();
  for (const entry of bundle.battles) {
    if (validateRecord(entry.record).length) continue;
    for (const e of (entry.record as BattleRecord).events) {
      const owner = eventOwners.get(e.event_id);
      if (owner && owner !== entry.battle_id) {
        duplicateBattles.add(owner);
        duplicateBattles.add(entry.battle_id);
      }
      eventOwners.set(e.event_id, entry.battle_id);
    }
  }
  for (const entry of bundle.battles) {
    if (
      entry.status === "invalid" ||
      duplicateBattles.has(entry.battle_id) ||
      validateRecord(entry.record).length
    ) {
      invalid++;
      continue;
    }
    const record = entry.record as BattleRecord;
    const first = record.events[0];
    if (first.event_type !== "battle_started") {
      invalid++;
      continue;
    }
    const complete = record.events.some(
      (e) => e.event_type === "battle_finished",
    );
    if (!complete) incomplete++;
    if (completedOnly && !complete) continue;
    const rulesKey = JSON.stringify([
      first.payload.rules,
      first.payload.cards,
      first.payload.decks,
      first.payload.initial_bags,
    ]);
    const key = JSON.stringify([first.payload.build_id, rulesKey]);
    if (!groups.has(key))
      groups.set(key, {
        build_id: first.payload.build_id,
        rules_key: rulesKey,
        records: [],
      });
    groups.get(key)!.records.push(record);
  }
  return {
    invalid,
    incomplete,
    read_errors: bundle.errors,
    completed_only: completedOnly,
    groups: [...groups.values()].map((group) => {
      const turns: Turn[] = [];
      const finishes: Extract<
        TelemetryEvent,
        { event_type: "battle_finished" }
      >[] = [];
      const carried = {
        player: { saved: 0, used: 0 },
        boss: { saved: 0, used: 0 },
      };
      for (const record of group.records) {
        let active: Turn | undefined;
        const pending: Partial<Record<Side, number[]>> = {};
        for (const event of record.events) {
          if (event.event_type === "turn_started") {
            active = {
              start: event,
              available: new Set(event.payload.available_card_ids),
              used: new Set(),
              finished: false,
              consumed: new Set(),
              newDrawn: event.payload.drawn.filter((m) => m.color !== "bomb")
                .length,
            };
            turns.push(active);
            const previous = pending[event.payload.side];
            if (previous) carried[event.payload.side].saved += previous.length;
          }
          if (event.event_type === "card_played" && active) {
            event.payload.available_card_ids.forEach((c) =>
              active!.available.add(c),
            );
            active.used.add(event.payload.card_id);
            active.newDrawn +=
              event.payload.effects?.drawn.filter((m) => m.color !== "bomb")
                .length ?? 0;
            event.payload.consumed.forEach((m) => {
              if (
                !active!.consumed.has(m.id) &&
                m.old &&
                pending[event.payload.side]?.includes(m.id)
              )
                carried[event.payload.side].used++;
              active!.consumed.add(m.id);
            });
          }
          if (event.event_type === "turn_ended" && active) {
            active.ended = event;
            pending[event.payload.side] = event.payload.saved.map((m) => m.id);
            active = undefined;
          }
          if (event.event_type === "battle_finished") {
            finishes.push(event);
            if (active) active.finished = true;
          }
        }
      }
      return {
        build_id: group.build_id,
        rules_key: group.rules_key,
        battles: group.records.length,
        draws: finishes.filter((e) => e.payload.result === "draw").length,
        incomplete: group.records.length - finishes.length,
        win_rate: rate(
          finishes.filter((e) => e.payload.result === "player").length,
          finishes.length,
        ),
        rounds_elapsed: finishes.map((e) => e.payload.rounds_elapsed),
        elapsed_ms: finishes
          .filter((e) => e.payload.clock_valid)
          .map((e) => e.payload.elapsed_ms),
        sides: Object.fromEntries(
          (["player", "boss"] as const).map((side) => {
            const own = turns.filter((t) => t.start.payload.side === side),
              completed = own.filter((t) => t.ended || t.finished),
              ended = own.filter((t) => t.ended);
            const first = group.records[0].events[0];
            const cardIds = new Set(
              first.event_type === "battle_started"
                ? (first.payload.decks?.[side] ?? first.payload.cards).map(
                    (c) => c.id,
                  )
                : [],
            );
            return [
              side,
              {
                carried_usage: rate(carried[side].used, carried[side].saved),
                card_usage: Object.fromEntries(
                  [...cardIds].map((id) => [
                    id,
                    rate(
                      completed.filter((t) => t.used.has(id)).length,
                      completed.filter((t) => t.available.has(id)).length,
                    ),
                  ]),
                ),
                carry_rate: rate(
                  ended.reduce((n, t) => n + t.ended!.payload.saved.length, 0),
                  ended.reduce((n, t) => n + t.newDrawn, 0),
                ),
                unable_rate: rate(
                  own.filter((t) => !t.start.payload.available_card_ids.length)
                    .length,
                  own.length,
                ),
              },
            ];
          }),
        ),
      };
    }),
  };
}
