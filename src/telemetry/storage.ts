import type { BattleRecord } from "./events";
import { validateRecord } from "./validation";
export const STORAGE_PREFIX = "throne.telemetry.v1.";
export interface StoragePort {
  readonly length: number;
  key(i: number): string | null;
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}
export interface ExportBattle {
  battle_id: string;
  status: "complete" | "incomplete" | "invalid";
  record: unknown;
  errors: string[];
  unsaved: boolean;
}
export interface ExportBundle {
  schema_version: 1;
  battles: ExportBattle[];
  corrupt_records: { key: string; raw: string; errors: string[] }[];
  errors: string[];
}

export class LogStorage {
  private memory = new Map<string, BattleRecord>();
  private persisted = new Map<string, string>();
  constructor(private storage: () => StoragePort) {}
  save(record: BattleRecord) {
    // 保存に失敗してもメモリ上の採番済みイベントを維持する。
    this.memory.set(record.battle_id, structuredClone(record));
    const key = STORAGE_PREFIX + record.battle_id;
    const storage = this.storage();
    const existing = storage.getItem(key);
    if (existing !== (this.persisted.get(key) ?? null))
      throw Error("保存先の競合・予期しない上書きを検出");
    const raw = JSON.stringify(record);
    storage.setItem(key, raw);
    this.persisted.set(key, raw);
  }
  exportBundle(): ExportBundle {
    const bundle: ExportBundle = {
      schema_version: 1,
      battles: [],
      corrupt_records: [],
      errors: [],
    };
    const records = new Map<string, { value: unknown; raw: string }>();
    try {
      const storage = this.storage();
      for (let i = 0; i < storage.length; i++) {
        const key = storage.key(i);
        if (!key?.startsWith(STORAGE_PREFIX)) continue;
        const raw = storage.getItem(key);
        if (raw === null) continue;
        try {
          records.set(key, { value: JSON.parse(raw), raw });
        } catch {
          bundle.corrupt_records.push({ key, raw, errors: ["JSON破損"] });
        }
      }
    } catch {
      bundle.errors.push("保存済みログの読込不可。メモリ上のログのみ出力");
    }
    const diskRecords = new Map(records);
    for (const [id, record] of this.memory) {
      const key = STORAGE_PREFIX + id,
        disk = records.get(key);
      if (!disk && this.persisted.has(key))
        bundle.corrupt_records.push({
          key,
          raw: this.persisted.get(key)!,
          errors: [
            "別タブ等で保存済みレコードが削除された。メモリ上の版も出力",
          ],
        });
      if (disk && disk.raw !== this.persisted.get(key)) {
        bundle.corrupt_records.push({
          key,
          raw: disk.raw,
          errors: ["別の書込み・削除との競合。メモリ上の版も出力"],
        });
      }
      records.set(key, { value: record, raw: JSON.stringify(record) });
    }
    for (const [key, { value, raw }] of records) {
      const errors = validateRecord(value);
      const id = key.slice(STORAGE_PREFIX.length);
      const record = value as Partial<BattleRecord> | null;
      if (record?.battle_id !== id) errors.push("保存キーと戦闘IDが不一致");
      bundle.battles.push({
        battle_id: id,
        status: errors.length
          ? "invalid"
          : record?.events?.some((e) => e.event_type === "battle_finished")
            ? "complete"
            : "incomplete",
        record: value,
        errors,
        unsaved: this.memory.has(id) && diskRecords.get(key)?.raw !== raw,
      });
    }
    // 別戦闘でも同じイベントIDを使うデータは正常集計から除外する。
    const seen = new Map<string, ExportBattle>();
    for (const battle of bundle.battles) {
      const record = battle.record as Partial<BattleRecord> | null;
      if (!Array.isArray(record?.events)) continue;
      for (const event of record.events) {
        if (!event || typeof event.event_id !== "string") continue;
        const previous = seen.get(event.event_id);
        if (previous && previous !== battle) {
          for (const b of [previous, battle]) {
            b.status = "invalid";
            b.errors.push("戦闘間のイベントID重複");
          }
        }
        seen.set(event.event_id, battle);
      }
    }
    return bundle;
  }
  clear() {
    const storage = this.storage();
    const keys: string[] = [];
    for (let i = 0; i < storage.length; i++) {
      const key = storage.key(i);
      if (key?.startsWith(STORAGE_PREFIX)) keys.push(key);
    }
    for (const key of keys) storage.removeItem(key);
    this.memory.clear();
    this.persisted.clear();
  }
}
export function exportJSON(store: LogStorage): string {
  return JSON.stringify(store.exportBundle(), null, 2);
}
