import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { BattleRecord } from "../events";

export interface Consent { enabled: boolean; epoch: number }
export interface TelemetryTransport {
  session(create: boolean): Promise<string | null>;
  consent(userId: string): Promise<Consent | null>;
  set(enabled: boolean, deleteExisting: boolean, userId: string): Promise<Consent>;
  // トークン取得後、RPC開始直前にcanSendを同期評価する。
  save(epoch: number, record: BattleRecord, userId: string, canSend: () => boolean): Promise<void>;
}

function decodeConsent(value: unknown): Consent {
  if (!value || typeof value !== "object" || !("enabled" in value) ||
    typeof value.enabled !== "boolean" || !("epoch" in value) ||
    !Number.isSafeInteger(value.epoch) || (value.epoch as number) < 0)
    throw Error("同意の応答が不正です。");
  return value as Consent;
}

// クライアント生成・認証は同意操作／回答済み状態の確認まで遅延する。
export class SupabaseTransport implements TelemetryTransport {
  private client?: SupabaseClient;
  constructor(private url: string, private key: string) {}
  private get db() {
    if (!this.url || !this.key) throw Error("Supabase未設定。外部送信はOFFです。");
    return this.client ??= createClient(this.url, this.key, {
      global: { fetch: async (input, init) => {
        const controller = new AbortController();
        const abort = () => controller.abort();
        const signal = init?.signal;
        if (signal?.aborted) abort();
        signal?.addEventListener("abort", abort, { once: true });
        const timer = setTimeout(abort, 10000);
        try { return await fetch(input, { ...init, signal: controller.signal }); }
        finally { clearTimeout(timer); signal?.removeEventListener("abort", abort); }
      } },
    });
  }
  async session(create: boolean) {
    const { data, error } = await this.db.auth.getSession();
    if (error) throw error;
    if (data.session) return data.session.user.id;
    if (!create) return null;
    const result = await this.db.auth.signInAnonymously();
    if (result.error) throw result.error;
    return result.data.user?.id ?? null;
  }
  private async token(userId: string) {
    const { data, error } = await this.db.auth.getSession();
    if (error || data.session?.user.id !== userId) throw Error("匿名認証が変わりました。");
    return "Bearer " + data.session.access_token;
  }
  async consent(userId: string) {
    const token = await this.token(userId);
    const { data, error } = await this.db.from("telemetry_consents")
      .select("enabled,epoch").setHeader("Authorization", token).maybeSingle();
    if (error) throw error;
    return data === null ? null : decodeConsent(data);
  }
  async set(enabled: boolean, deleteExisting: boolean, userId: string) {
    const token = await this.token(userId);
    const { data, error } = await this.db.rpc("set_telemetry", {
      enabled, delete_existing: deleteExisting,
    }).setHeader("Authorization", token);
    if (error) throw error;
    return decodeConsent(data);
  }
  async save(epoch: number, record: BattleRecord, userId: string, canSend: () => boolean) {
    const token = await this.token(userId);
    // トークン待ちの間の停止・削除も、Collectorの最新判定で拒否する。
    // この確認からRPC開始までにawaitを挟まない。
    if (!canSend()) return;
    const { error } = await this.db.rpc("save_battle", { epoch, record }).setHeader("Authorization", token);
    if (error) throw error;
  }
}
