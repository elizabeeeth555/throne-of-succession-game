import { browserLogs } from "../browser";
import type { BattleRecord } from "../events";
import { Collector } from "./collector";
import { SupabaseTransport } from "./client";

export const collector = new Collector({
  storage: () => window.localStorage,
  records: () => browserLogs.exportBundle().battles
    .filter(b => b.status !== "invalid")
    .map(b => b.record as BattleRecord),
  transport: new SupabaseTransport(
    import.meta.env.VITE_SUPABASE_URL ?? "",
    import.meta.env.VITE_SUPABASE_ANON_KEY ?? "",
  ),
  now: () => Date.now(),
  id: () => crypto.randomUUID(),
});
