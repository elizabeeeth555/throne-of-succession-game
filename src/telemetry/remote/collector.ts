import type { BattleRecord } from "../events";
import type { StoragePort } from "../storage";
import type { Consent, TelemetryTransport } from "./client";

export const REMOTE_PREFIX = "throne.remote.v1.";
const CHOICE = REMOTE_PREFIX + "choice";
const USER = REMOTE_PREFIX + "user";
const FENCE = REMOTE_PREFIX + "fence";
const PENDING = REMOTE_PREFIX + "pending.";
const META = REMOTE_PREFIX + "battle.";
export const RETRY_MS = 7 * 24 * 60 * 60 * 1000;
export const MAX_BYTES = 256 * 1024;
interface Meta { battleId: string; userId: string; epoch: number; retryUntil: number }
interface Pending { userId: string; enabled: boolean; deleteExisting: boolean }
export interface CollectionState {
  answered: boolean;
  enabled: boolean;
  pending: boolean;
  busy: boolean;
  message: string;
}
interface Environment {
  storage: () => StoragePort;
  transport: TelemetryTransport;
  records: () => BattleRecord[];
  now: () => number;
  id: () => string;
  withConsentLock?: (work: () => Promise<void>) => Promise<void>;
}

export class Collector {
  state: CollectionState = { answered: false, enabled: false, pending: false, busy: false, message: "送信OFF" };
  private listeners = new Set<() => void>();
  private authority?: Consent & { userId: string; fence: string | null };
  private running?: Promise<void>;
  private refreshRequested = false;
  private sending = new Set<string>();
  private observed = new Map<string, number>();
  private requested = new Map<string, BattleRecord>();
  constructor(private env: Environment) {}
  subscribe = (listener: () => void) => {
    this.listeners.add(listener);
    return () => { this.listeners.delete(listener); };
  };
  snapshot = () => this.state;
  private update(patch: Partial<CollectionState>) {
    this.state = { ...this.state, ...patch };
    for (const listener of this.listeners) listener();
  }
  private keys(prefix: string) {
    const store = this.env.storage(), keys: string[] = [];
    for (let i = 0; i < store.length; i++) {
      const key = store.key(i);
      if (key?.startsWith(prefix)) keys.push(key);
    }
    return keys.sort();
  }
  private choice() { return this.env.storage().getItem(CHOICE); }
  private fail(message: string) {
    this.authority = undefined;
    this.update({ enabled: false, message });
  }
  private allowed() {
    const a = this.authority;
    if (!a?.enabled) return false;
    if (!this.consentLock()) {
      this.fail("Web Locksを利用できないため送信OFFです。保留要求は保持します。");
      return false;
    }
    return this.choice() === "yes" &&
      this.env.storage().getItem(FENCE) === a.fence && this.keys(PENDING).length === 0;
  }
  // 停止・削除は個別キーに保存する。別タブの未完了要求を上書きしない。
  async change(enabled: boolean, deleteExisting: boolean) {
    const knownUser = this.authority?.userId;
    this.fail("処理中：送信OFF");
    this.update({ answered: true, busy: true });
    try {
      const store = this.env.storage();
      const fence = this.env.id();
      store.setItem(FENCE, fence);
      store.setItem(CHOICE, enabled ? "yes" : "no");
      if (enabled && !deleteExisting) {
        // 再同意は明示操作のみ。失敗した同意開始は自動再実行しない。
        await this.running;
        await this.withConsentLock(async () => {
          await this.drainPending();
          // ロック待ちの間に選ばれた停止・削除を、古い再同意で上書きしない。
          if (store.getItem(FENCE) !== fence || this.choice() !== "yes") return;
          const userId = await this.env.transport.session(true);
          if (!userId) throw Error("匿名認証できませんでした。");
          store.setItem(USER, userId);
          if (store.getItem(FENCE) !== fence || this.choice() !== "yes") return;
          const consent = await this.env.transport.set(true, false, userId);
          if (store.getItem(FENCE) !== fence || this.choice() !== "yes" || !this.consentLock()) return;
          this.authority = { ...consent, userId, fence };
          this.update({ enabled: consent.enabled, message: consent.enabled ? "送信ON（次の新規戦闘から）" : "送信OFF" });
        });
      } else {
        // 非同意者に匿名アカウントを作らない。既存本人だけに停止・削除を要求する。
        const userId = knownUser ?? store.getItem(USER);
        if (!userId) {
          if (deleteExisting) throw Error("本人の匿名認証がありません。過去のサーバーログを削除できません。");
          this.update({ message: "送信OFF" });
          return;
        }
        store.setItem(PENDING + this.env.id(), JSON.stringify({ userId, enabled, deleteExisting } satisfies Pending));
        this.update({ pending: true, message: "処理待ち：送信OFF" });
        await this.refresh();
      }
    } catch {
      this.fail("同意・停止・削除を確認できません。送信OFF。未完了の要求は処理待ちです。");
    } finally { this.update({ busy: false }); }
  }
  async decline() {
    // 初回非同意ではSupabase自体へアクセスしない。
    try {
      this.env.storage().setItem(CHOICE, "no");
      this.env.storage().setItem(FENCE, this.env.id());
    } catch { this.update({ message: "回答を保存できません。今回は送信OFFです。" }); }
    this.authority = undefined;
    this.update({ answered: true, enabled: false });
  }
  private consentLock(): Environment["withConsentLock"] {
    // 注入・ブラウザとも同じ経路で取得する。利用可否を初期化時に固定しない。
    const injected = this.env.withConsentLock;
    if (typeof injected === "function") return work => injected(work);
    const locks = globalThis.navigator?.locks;
    if (typeof locks?.request !== "function") return undefined;
    return async work => { await locks.request(REMOTE_PREFIX + "consent", work); };
  }
  private async withConsentLock(work: () => Promise<void>): Promise<void> {
    const lock = this.consentLock();
    if (!lock) throw Error("同意処理にはWeb Locksが必要です。");
    await lock(work);
  }
  private async confirmConsentLock() {
    try {
      // APIの存在だけでなく、権限等によりロック取得が拒否される場合も確認する。
      // 確認後すぐ解放し、通信中の停止・削除をロック待ちにしない。
      await this.withConsentLock(async () => {});
      if (!this.consentLock()) throw Error("Web Locksが利用できなくなりました。");
      return true;
    } catch {
      this.fail("Web Locksを利用できないため送信OFFです。保留要求は保持します。");
      return false;
    }
  }
  private async restorePending() {
    const pending = this.keys(PENDING).length > 0;
    this.update({ pending });
    if (!pending && this.choice() !== "yes") return;
    // 同意の復元では、保留要求がなくてもロックの安全性を確認する。
    await this.withConsentLock(() => this.drainPending());
  }
  private async drainPending() {
    let keys = this.keys(PENDING);
    this.update({ pending: !!keys.length });
    if (!keys.length) return;
    const userId = await this.env.transport.session(false);
    // 別タブから処理中に増えた要求も拾う。大量要求時はOFFのまま次回へ回す。
    for (let processed = 0; keys.length && processed < 32; processed++) {
      const key = keys[0];
      const raw = this.env.storage().getItem(key);
      if (raw !== null) {
        const value: Pending = JSON.parse(raw);
        if (!userId || value.userId !== userId || typeof value.enabled !== "boolean" || typeof value.deleteExisting !== "boolean")
          throw Error("未完了要求の本人認証がありません。");
        // 古い「同意維持削除」が後着しても、その後の停止を取り消さない。
        await this.env.transport.set(value.enabled && this.choice() === "yes", value.deleteExisting, userId);
        this.env.storage().removeItem(key);
      }
      keys = this.keys(PENDING);
    }
    this.update({ pending: !!keys.length });
    if (keys.length) throw Error("停止・削除の処理待ちです。");
  }
  refresh = (): Promise<void> => {
    // 実行中のPromiseを共有しても、後から来た復元要求は次のpassで処理する。
    // オフライン失敗だけでは再実行せず、無限リトライを避ける。
    this.refreshRequested = true;
    if (this.running) return this.running;
    this.running = this.restoreRequested();
    return this.running;
  };
  private async restoreRequested() {
    try {
      do {
        this.refreshRequested = false;
        await this.restore();
      } while (this.refreshRequested);
    } finally {
      // 追加要求の最終確認とrunningの解除の間にPromiseの境界を挟まない。
      this.running = undefined;
    }
  }
  private async restore() {
    this.authority = undefined;
    this.update({ enabled: false });
    try {
      const choice = this.choice();
      this.update({ answered: choice === "yes" || choice === "no" });
      await this.restorePending();
      if (this.choice() !== "yes") { this.update({ message: "送信OFF" }); return; }
      const fence = this.env.storage().getItem(FENCE);
      const userId = await this.env.transport.session(false);
      if (!userId) throw Error("有効な匿名セッションがありません。");
      const consent = await this.env.transport.consent(userId);
      if (!await this.confirmConsentLock()) return;
      if (this.env.storage().getItem(FENCE) !== fence || this.keys(PENDING).length) return;
      if (!consent?.enabled) { this.fail("送信OFF。再開には明示的な同意が必要です。"); return; }
      this.env.storage().setItem(USER, userId);
      this.authority = { ...consent, userId, fence };
      this.update({ enabled: true, message: "送信ON" });
      await this.retry();
    } catch { this.fail("通信・保存・認証を確認できません。送信OFF／未完了要求は処理待ちです。"); }
  }
  observe(record: BattleRecord, newBattle: boolean) {
    try {
      if (newBattle && this.allowed()) {
        const first = record.events[0];
        if (first?.event_type !== "battle_started") return;
        const started = Date.parse(first.payload.started_at);
        if (!Number.isFinite(started) || started > this.env.now() + 300000) return;
        const a = this.authority!;
        this.env.storage().setItem(META + record.battle_id, JSON.stringify({
          battleId: record.battle_id, userId: a.userId, epoch: a.epoch, retryUntil: started + RETRY_MS,
        } satisfies Meta));
      }
      // 同じ遷移でturn_endedの後にturn_startedも生成されるため末尾だけを見ない。
      const previous = this.observed.get(record.battle_id) ?? 0;
      this.observed.set(record.battle_id, record.events.length);
      const trigger = record.events.slice(previous).some(e => e.event_type === "battle_finished" ||
        (e.event_type === "turn_ended" && e.payload.side === "player"));
      if (trigger) {
        this.requested.set(record.battle_id, structuredClone(record));
        void this.send(record);
      }
    } catch { this.update({ message: "送信管理情報を保存できません。戦闘は継続できます。" }); }
  }
  private eligible(record: BattleRecord) {
    if (!this.allowed()) return null;
    const raw = this.env.storage().getItem(META + record.battle_id);
    if (!raw) return null;
    const meta: Meta = JSON.parse(raw), a = this.authority!;
    if (meta.battleId !== record.battle_id || meta.userId !== a.userId || meta.epoch !== a.epoch ||
      !Number.isFinite(meta.retryUntil) || this.env.now() >= meta.retryUntil ||
      meta.retryUntil > this.env.now() + RETRY_MS + 300000 ||
      new TextEncoder().encode(JSON.stringify(record)).length > MAX_BYTES) return null;
    return meta;
  }
  private async send(record: BattleRecord) {
    // Recorderの配列は追記されるため、awaitをまたぐ比較には固定コピーを使う。
    record = structuredClone(record);
    try {
      const meta = this.eligible(record);
      if (!meta || this.sending.has(record.battle_id)) return;
      this.sending.add(record.battle_id);
      try {
        // 別タブで認証が変わった場合にも、旧ユーザーのログを新ユーザーへ保存しない。
        const userId = await this.env.transport.session(false);
        if (userId !== meta.userId || !this.eligible(record)) return;
        if (!await this.confirmConsentLock() || !this.eligible(record)) return;
        await this.env.transport.save(meta.epoch, record, meta.userId);
        if (!this.allowed()) return;
        // 送信中に新しい確定スナップショットが保存された場合だけ追送する。
        const latest = this.requested.get(record.battle_id);
        if (latest && latest.events.length > record.events.length && this.eligible(latest)) {
          this.sending.delete(record.battle_id);
          await this.send(latest);
        }
      } finally { this.sending.delete(record.battle_id); }
    } catch { this.update({ message: "ログ送信失敗。端末内ログは保持し、再接続時に再試行します。" }); }
  }
  async retry() {
    if (!this.allowed()) return;
    for (const record of this.env.records()) {
      if (record.events.some(e => e.event_type === "battle_finished" || (e.event_type === "turn_ended" && e.payload.side === "player")))
        await this.send(record);
    }
  }
}
