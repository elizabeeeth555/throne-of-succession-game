import type { BattleRecord } from "./events";

const object = (v: unknown): v is Record<string, unknown> =>
  !!v && typeof v === "object" && !Array.isArray(v);
const number = (v: unknown) =>
  typeof v === "number" && Number.isFinite(v) && v >= 0;
const strings = (v: unknown) =>
  Array.isArray(v) &&
  v.every((x) => typeof x === "string") &&
  new Set(v).size === v.length;
const mana = (v: unknown) =>
  Array.isArray(v) &&
  v.every(
    (m) =>
      object(m) &&
      Number.isInteger(m.id) &&
      (m.id as number) > 0 &&
      ["red", "blue", "yellow"].includes(String(m.color)) &&
      typeof m.old === "boolean" &&
      (m.tuned === undefined || typeof m.tuned === "boolean"),
  ) &&
  new Set(v.map((m) => m.id)).size === v.length;
const actor = (v: unknown) =>
  object(v) &&
  ["hp", "barrier", "counter"].every((k) => number(v[k])) &&
  typeof v.amp === "boolean";
const pair = (v: unknown) => object(v) && number(v.player) && number(v.boss);
const side = (v: unknown) => v === "player" || v === "boss";
const bags = (v: unknown) =>
  object(v) &&
  ["player", "boss"].every(
    (s) =>
      object(v[s]) &&
      ["red", "blue", "yellow"].every((c) =>
        number((v[s] as Record<string, unknown>)[c]),
      ),
  );
function validPayload(type: unknown, p: unknown): boolean {
  if (!object(p)) return false;
  switch (type) {
    case "battle_started":
      if (
        p.decks !== undefined &&
        (!object(p.decks) ||
          !["player", "boss"].every((side) => {
            const deck = (p.decks as Record<string, unknown>)[side];
            return (
              Array.isArray(deck) &&
              deck.length > 0 &&
              deck.every(
                (c) =>
                  object(c) &&
                  typeof c.id === "string" &&
                  typeof c.name === "string" &&
                  Array.isArray(c.cost) &&
                  c.cost.every((v: unknown) =>
                    ["red", "blue", "yellow", "any"].includes(String(v)),
                  ) &&
                  ["damage", "barrier", "counter"].every((k) => number(c[k])),
              )
            );
          }))
      )
        return false;
      return (
        typeof p.build_id === "string" &&
        !!p.build_id &&
        number(p.seed) &&
        pair(p.initial_hp) &&
        bags(p.initial_bags) &&
        typeof p.started_at === "string" &&
        Number.isFinite(Date.parse(p.started_at)) &&
        object(p.rules) &&
        ["hp", "bag", "draw", "pool", "conversions", "amplification"].every(
          (k) => number((p.rules as Record<string, unknown>)[k]),
        ) &&
        typeof p.rules.conversionEnabled === "boolean" &&
        Array.isArray(p.cards) &&
        p.cards.length > 0 &&
        p.cards.every(
          (c) =>
            object(c) &&
            typeof c.id === "string" &&
            typeof c.name === "string" &&
            Array.isArray(c.cost) &&
            c.cost.every((x: unknown) =>
              ["red", "blue", "yellow", "any"].includes(String(x)),
            ) &&
            ["damage", "barrier", "counter"].every((k) => number(c[k])),
        )
      );
    case "turn_started":
      return (
        side(p.side) &&
        number(p.round) &&
        mana(p.drawn) &&
        mana(p.carried) &&
        bags(p.bags) &&
        strings(p.available_card_ids) &&
        actor(p.actor_state) &&
        mana(p.boss_preview) &&
        mana(p.reserved) &&
        mana(p.additional)
      );
    case "card_played":
      if (
        p.effects !== undefined &&
        (!object(p.effects) ||
          !["paid", "returned", "drawn", "destroyed"].every((k) =>
            mana((p.effects as Record<string, unknown>)[k]),
          ) ||
          !object(p.effects.options))
      )
        return false;
      return (
        side(p.side) &&
        number(p.round) &&
        typeof p.card_id === "string" &&
        strings(p.available_card_ids) &&
        mana(p.mana_before) &&
        mana(p.consumed) &&
        object(p.changes) &&
        ["player", "boss"].every((s) => {
          const c = (p.changes as Record<string, unknown>)[s];
          return object(c) && actor(c.before) && actor(c.after);
        })
      );
    case "turn_ended":
      return (
        side(p.side) &&
        number(p.round) &&
        mana(p.saved) &&
        mana(p.discarded) &&
        strings(p.unused_card_ids) &&
        strings(p.available_card_ids)
      );
    case "battle_finished":
      return (
        ["player", "boss", "draw"].includes(String(p.result)) &&
        side(p.side) &&
        pair(p.final_hp) &&
        number(p.rounds_elapsed) &&
        typeof p.clock_valid === "boolean" &&
        (p.clock_valid
          ? number(p.elapsed_ms) && (p.elapsed_ms as number) >= 0
          : p.elapsed_ms === null)
      );
    default:
      return false;
  }
}
export function validateRecord(value: unknown): string[] {
  if (
    !object(value) ||
    value.schema_version !== 1 ||
    typeof value.battle_id !== "string" ||
    !value.battle_id ||
    typeof value.session_id !== "string" ||
    !value.session_id ||
    !Array.isArray(value.events) ||
    !strings(value.issues)
  )
    return ["レコード形式が不正"];
  const errors: string[] = [...(value.issues as string[])];
  const ids = new Set<string>();
  let finished = false;
  let previousTime = -Infinity;
  let active: { side: unknown; round: unknown } | undefined;
  const events = value.events;
  // 保存時のルールを使用する。後のゲーム版でプール上限が変わっても旧ログを正しく検証する。
  const firstEvent = events[0];
  const poolLimit =
    object(firstEvent) &&
    object(firstEvent.payload) &&
    object(firstEvent.payload.rules) &&
    number(firstEvent.payload.rules.pool)
      ? Number(firstEvent.payload.rules.pool)
      : null;
  events.forEach((e, i) => {
    if (!object(e)) {
      errors.push(`イベント${i + 1}が不正`);
      return;
    }
    if (
      e.schema_version !== 1 ||
      e.battle_id !== value.battle_id ||
      e.session_id !== value.session_id ||
      typeof e.event_id !== "string" ||
      !e.event_id ||
      e.sequence !== i + 1 ||
      typeof e.occurred_at !== "string" ||
      !Number.isFinite(Date.parse(e.occurred_at)) ||
      !validPayload(e.event_type, e.payload)
    ) {
      errors.push(`イベント${i + 1}の必須項目・連番が不正`);
      return;
    }
    if (ids.has(e.event_id)) errors.push("イベントID重複");
    ids.add(e.event_id);
    const time = Date.parse(e.occurred_at);
    if (time < previousTime) errors.push("時計が逆行");
    previousTime = time;
    if (finished) errors.push("決着後のイベント");
    if (i === 0 && e.event_type !== "battle_started")
      errors.push("開始イベント欠落");
    if (i > 0 && e.event_type === "battle_started")
      errors.push("開始イベント重複");
    const p = e.payload as Record<string, unknown>;
    if (e.event_type === "battle_started" && p.started_at !== e.occurred_at)
      errors.push("開始日時不整合");
    if (e.event_type === "turn_started") {
      const drawn = p.drawn as { id: number; old: boolean }[],
        carried = p.carried as { id: number; old: boolean }[];
      if (
        !drawn.every((m) => !m.old) ||
        !carried.every((m) => m.old) ||
        new Set([...drawn, ...carried].map((m) => m.id)).size !==
          drawn.length + carried.length
      )
        errors.push("新規・持ち越しマナが不正");
      if (
        p.side === "boss" &&
        ((p.reserved as unknown[]).length !== 1 ||
          (p.additional as unknown[]).length !== 2 ||
          JSON.stringify(drawn) !==
            JSON.stringify([
              ...(p.reserved as unknown[]),
              ...(p.additional as unknown[]),
            ]))
      )
        errors.push("ボス抽選境界不整合");
      if (p.side === "player" && (p.boss_preview as unknown[]).length !== 1)
        errors.push("ボス予告欠落");
      if (active) errors.push("ターン開始重複");
      active = { side: p.side, round: p.round };
    }
    if (
      e.event_type === "card_played" ||
      e.event_type === "turn_ended" ||
      e.event_type === "battle_finished"
    ) {
      if (
        !active ||
        p.side !== active.side ||
        (e.event_type !== "battle_finished" && p.round !== active.round)
      )
        errors.push("ターン境界不正");
      if (e.event_type === "turn_ended") active = undefined;
    }
    if (e.event_type === "card_played") {
      const consumed = p.consumed as { id: number }[],
        before = p.mana_before as { id: number }[];
      if (
        !(p.available_card_ids as string[]).includes(p.card_id as string) ||
        !consumed.length ||
        !consumed.every((m) =>
          before.some((b) => JSON.stringify(b) === JSON.stringify(m)),
        )
      )
        errors.push("カード使用・消費マナ不整合");
    }
    if (
      e.event_type === "turn_ended" &&
      ((p.saved as { old: boolean }[]).some((m) => m.old) ||
        poolLimit === null ||
        (p.saved as unknown[]).length > poolLimit)
    )
      errors.push("保存マナが不正");
    if (e.event_type === "battle_finished") {
      if (events[i - 1]?.event_type !== "card_played")
        errors.push("決着直前カード欠落");
      const first = events[0];
      if (
        p.clock_valid &&
        (!object(first) ||
          typeof first.occurred_at !== "string" ||
          p.elapsed_ms !== time - Date.parse(first.occurred_at))
      )
        errors.push("経過時間不整合");
      if (!p.clock_valid) errors.push("経過時間無効");
      finished = true;
    }
  });
  if (events.length < 2 || events[1]?.event_type !== "turn_started")
    errors.push("初期ターン開始欠落");
  return [...new Set(errors)];
}
export function isRecord(value: unknown): value is BattleRecord {
  return validateRecord(value).length === 0;
}
