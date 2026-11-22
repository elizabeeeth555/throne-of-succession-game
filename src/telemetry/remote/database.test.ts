import { PGlite } from "@electric-sql/pglite";
import { beforeAll, afterAll, describe, expect, it } from "vitest";
import migration from "../../../supabase/migrations/202611200001_telemetry.sql?raw";
import retention from "../../../supabase/migrations/202611200002_retention.sql?raw";

const one = "00000000-0000-0000-0000-000000000001";
const two = "00000000-0000-0000-0000-000000000002";
let db: PGlite;
async function as(user: string | null, role = "authenticated") {
  await db.exec(`reset role; set request.jwt.claim.sub = '${user ?? ""}'; set role ${role}`);
}
function record(id: string, count = 1, started = new Date().toISOString(), finished = false) {
  return { schema_version: 1, battle_id: id, events: Array.from({ length: count }, (_, i) => ({
    battle_id: id, event_type: i === 0 ? "battle_started" : finished && i === count - 1 ? "battle_finished" : "turn_started",
    payload: i === 0 ? { started_at: started } : {},
  })) };
}
async function set(enabled: boolean, remove = false) {
  const r = await db.query<{ value: { enabled: boolean; epoch: number } }>("select public.set_telemetry($1,$2) as value", [enabled, remove]);
  return r.rows[0].value.epoch;
}
async function save(epoch: number, value: unknown) {
  await db.query("select public.save_battle($1,$2::jsonb)", [epoch, JSON.stringify(value)]);
}
beforeAll(async () => {
  db = new PGlite();
  await db.exec(`create role anon; create role authenticated;
    create schema auth;
    create table auth.users(id uuid primary key);
    insert into auth.users values ('${one}'), ('${two}');
    create function auth.uid() returns uuid language sql stable as
    $$select nullif(current_setting('request.jwt.claim.sub', true),'')::uuid$$;
    grant usage on schema auth, public to anon, authenticated;
    grant execute on function auth.uid() to anon, authenticated;`);
  await db.exec(migration);
}, 30000);
afterAll(async () => { await db?.close(); });

describe("TEL-002 PostgreSQL SQL/RLS（ローカルPGlite、Supabase実環境ではない）", () => {
  it("同一内容は成功、イベント増加のみ更新し、初回受信日時を保持する", async () => {
    await as(one); const epoch = await set(true);
    const r = record("ordering"); await save(epoch, r); await save(epoch, r);
    const first = await db.query("select first_received_at from public.telemetry_battles where battle_id='ordering'");
    const more = record("ordering", 2, r.events[0].payload.started_at);
    await save(epoch, more);
    expect((await db.query("select first_received_at from public.telemetry_battles where battle_id='ordering'")).rows).toEqual(first.rows);
    await expect(save(epoch, r)).rejects.toThrow("stale");
    await expect(save(epoch, { ...more, extra: true })).rejects.toThrow("stale");
    const done = record("ordering", 3, r.events[0].payload.started_at, true);
    await save(epoch, done); await save(epoch, done);
    await expect(save(epoch, record("ordering", 4))).rejects.toThrow("finished");
  });
  it("他人を参照できず、テーブル直接変更・未認証RPCを拒否する", async () => {
    await as(two); const epoch = await set(true);
    expect((await db.query("select * from public.telemetry_battles")).rows).toHaveLength(0);
    expect((await db.query("select user_id from public.telemetry_consents")).rows).toEqual([{ user_id: two }]);
    await expect(db.exec("delete from public.telemetry_battles")).rejects.toThrow("permission denied");
    await expect(db.exec("update public.telemetry_consents set enabled=true")).rejects.toThrow("permission denied");
    await expect(db.exec(`insert into public.telemetry_battles(user_id,battle_id,epoch,record) values('${one}','illegal',1,'{}')`)).rejects.toThrow("permission denied");
    await save(epoch, record("mine")); await set(false, true);
    await as(one); expect((await db.query("select battle_id from public.telemetry_battles")).rows).toEqual([{ battle_id: "ordering" }]);
    await as(null, "anon"); await expect(set(true)).rejects.toThrow("permission denied");
    await expect(save(epoch, record("anon"))).rejects.toThrow("permission denied");
    await expect(db.exec("select * from public.telemetry_battles")).rejects.toThrow("permission denied");
    await as(null); await expect(set(true)).rejects.toThrow("authentication required");
  });
  it("保存→削除／削除→旧世代保存の両順序で復活せず、再同意でも旧世代を拒否する", async () => {
    await as(two); const old = await set(true);
    await save(old, record("race")); const next = await set(true, true);
    await expect(save(old, record("race", 2))).rejects.toThrow("epoch rejected");
    expect((await db.query("select * from public.telemetry_battles")).rows).toHaveLength(0);
    await save(next, record("next")); await set(false);
    await expect(save(next, record("next", 2))).rejects.toThrow("epoch rejected");
    const newer = await set(true); expect(newer).toBeGreaterThan(next);
    await expect(save(next, record("late"))).rejects.toThrow("epoch rejected");
  });
  it("7日超・未来・256KiB超・不正形式・戦闘ID不一致を拒否する", async () => {
    await as(two); const epoch = await set(true);
    for (const value of [
      {}, { ...record("bad"), events: {} }, record("old", 1, new Date(Date.now() - 8 * 86400000).toISOString()),
      record("future", 1, new Date(Date.now() + 3600000).toISOString()),
      { ...record("large"), issues: ["x".repeat(262144)] },
      { ...record("mismatch"), battle_id: "different" }, record("infinite", 1, "infinity"),
    ]) await expect(save(epoch, value)).rejects.toThrow();
  });
  it("初回受信から90日で更新不可、日次ジョブのDELETEが期限到来分だけ削除する", async () => {
    await as(two); const epoch = await set(true);
    await save(epoch, record("expired")); await save(epoch, record("recent"));
    await db.exec("reset role; update public.telemetry_battles set first_received_at = now() - interval '90 days' where battle_id='expired'");
    await as(two); await expect(save(epoch, record("expired", 2))).rejects.toThrow("expired");
    await db.exec("reset role");
    const cleanup = retention.match(/\$\$([\s\S]*?)\$\$/)![1]; await db.exec(cleanup);
    await as(two); const ids = (await db.query<{ battle_id: string }>("select battle_id from public.telemetry_battles")).rows.map(r => r.battle_id);
    expect(ids).not.toContain("expired"); expect(ids).toContain("recent");
    expect(retention).toContain("0 3 * * *");
  });
});
