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
  error: string | null;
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
  state: CollectionState = { answered: false, enabled: false, pending: false, busy: false, message: "送信OFF", error: null };
  private listeners = new Set<() => void>();
  private authority?: Consent & { userId: string; fence: string | null };
  private running?: Promise<void>;
  private refreshRequested = false;
  // 保存失敗後は、同じ画面での復元でも明示操作まで送信を再開しない。
  private requiresAction = false;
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
  private fail(message: string, showError = false) {
    this.authority = undefined;
    this.update({ enabled: false, message, error: showError ? message : null });
  }
  private allowed() {
    const a = this.authority;
    if (this.requiresAction || !a?.enabled) return false;
    if (!this.consentLock()) {
      this.fail("Web Locksを利用できないため送信OFFです。保留要求は保持します。", true);
      return false;
    }
    return this.choice() === "yes" &&
      this.env.storage().getItem(FENCE) === a.fence && this.keys(PENDING).length === 0;
  }
  // 停止・削除は個別キーに保存する。別タブの未完了要求を上書きしない。
  async change(enabled: boolean, deleteExisting: boolean) {
    const knownUser = this.authority?.userId;
    // 初回の同意失敗を「回答済み」にしない。再読込後も再選択できるようにする。
    const firstConsent = !this.state.answered && enabled && !deleteExisting;
    let attemptFence: string | null = null;
    this.fail("処理中：送信OFF");
    this.requiresAction = true;
    this.update({ busy: true });
    let settingsSaved = false, pendingSaved = false, revocationSaved = false;
    try {
      const store = this.env.storage();
      // 失敗し得るFENCE・Pending保存より先に、再読込時の自動同意復元を止める。
      try { store.setItem(CHOICE, "no"); revocationSaved = true; }
      catch (error) {
        // 容量超過等で書けなくても、削除できれば古いyesを残さない。
        try { store.removeItem(CHOICE); revocationSaved = true; }
        catch { /* 保存も削除も不能な場合はメモリ上のOFFだけを維持する。 */ }
        throw error;
      }
      const fence = this.env.id();
      if (firstConsent) attemptFence = fence;
      if (enabled && !deleteExisting) {
        store.setItem(FENCE, fence);
        store.setItem(CHOICE, "yes");
        settingsSaved = true;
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
          this.requiresAction = false;
          this.authority = { ...consent, userId, fence };
          this.update({ answered: true, enabled: consent.enabled, error: null, message: consent.enabled ? "送信ON（次の新規戦闘から）" : "送信OFF" });
        });
      } else {
        // 非同意者に匿名アカウントを作らない。既存本人だけに停止・削除を要求する。
        const userId = knownUser ?? store.getItem(USER);
        if (!userId) {
          if (deleteExisting) throw Error("本人の匿名認証がありません。過去のサーバーログを削除できません。");
          this.requiresAction = false;
          this.update({ message: "送信OFF" });
          return;
        }
        store.setItem(PENDING + this.env.id(), JSON.stringify({ userId, enabled, deleteExisting } satisfies Pending));
        pendingSaved = true;
        this.update({ pending: true, message: "処理待ち：送信OFF" });
        store.setItem(FENCE, fence);
        // 同意維持は要求・失効情報の保存後に戻す。Pendingがある間は送信できない。
        if (enabled) store.setItem(CHOICE, "yes");
        settingsSaved = true;
        this.requiresAction = false;
        await this.refresh();
      }
    } catch (error) {
      // 初回同意のRPC失敗時は、未確定のyesを残して起動時に同意済み扱いしない。
      // 他タブによる新しい選択があれば、その設定には触れない。
      if (firstConsent) {
        try {
          const store = this.env.storage();
          if (attemptFence && store.getItem(FENCE) === attemptFence && store.getItem(CHOICE) === "yes")
            store.removeItem(CHOICE);
          this.update({ answered: this.choice() !== null });
        } catch { this.update({ answered: true }); }
      }
      const missingConfig = error instanceof Error && error.message === "Supabase未設定。外部送信はOFFです。";
      if (!settingsSaved) {
        this.update({ pending: pendingSaved });
        if (!revocationSaved && !pendingSaved && (!enabled || deleteExisting)) {
          // 端末に何も残せない場合も、通信可能ならサーバーを停止して再読込を防御する。
          try {
            const userId = knownUser ?? this.env.storage().getItem(USER);
            if (userId) {
              await this.withConsentLock(async () => { await this.env.transport.set(false, deleteExisting, userId); });
              const confirmed = deleteExisting ? "停止・削除" : "停止";
              this.fail(`要求を端末に保存できませんでした。サーバーの${confirmed}は確認済みです。送信OFF。設定の再操作が必要です。`, true);
              return;
            }
          } catch { /* 通信も不可なら、未保存と再操作の必要性を下で通知する。 */ }
        }
        this.fail(pendingSaved
          ? "端末設定を保存できませんでした。送信OFF。保存済み要求は処理待ちです。設定の再操作が必要です。"
          : "要求を保存できませんでした。送信OFF。再操作が必要です。", true);
      } else {
        this.fail(missingConfig
          ? "この環境にSupabase接続設定がありません。同意は成立していません。送信OFF。"
          : "同意・停止・削除を確認できません。送信OFF。設定から再操作してください。", true);
      }
    } finally { this.update({ busy: false }); }
  }
  async decline() {
    // 初回非同意ではSupabase自体へアクセスしない。
    try {
      this.env.storage().setItem(CHOICE, "no");
      this.env.storage().setItem(FENCE, this.env.id());
    } catch { this.update({ message: "回答を保存できません。今回は送信OFFです。" }); }
    this.authority = undefined;
    this.update({ answered: true, enabled: false, error: null });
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
    this.update({ enabled: false, error: null });
    try {
      const choice = this.choice();
      this.update({ answered: choice === "yes" || choice === "no" });
      await this.restorePending();
      if (this.requiresAction) {
        this.fail("端末設定を保存できませんでした。送信OFF。再操作が必要です。", true);
        return;
      }
      if (this.choice() !== "yes") { this.update({ message: "送信OFF" }); return; }
      const fence = this.env.storage().getItem(FENCE);
      const userId = await this.env.transport.session(false);
      if (!userId) throw Error("有効な匿名セッションがありません。");
      const consent = await this.env.transport.consent(userId);
      if (!await this.confirmConsentLock()) return;
      if (this.requiresAction || this.choice() !== "yes" || this.env.storage().getItem(FENCE) !== fence || this.keys(PENDING).length) return;
      if (!consent?.enabled) { this.fail("送信OFF。再開には明示的な同意が必要です。"); return; }
      this.env.storage().setItem(USER, userId);
      this.authority = { ...consent, userId, fence };
      this.update({ enabled: true, message: "送信ON", error: null });
      await this.retry();
    } catch {
      this.fail("通信・保存・認証を確認できません。送信OFF。" +
        (this.state.pending ? "保存済み要求は処理待ちです。" : "設定から再操作してください。"), true);
    }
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
        await this.env.transport.save(meta.epoch, record, meta.userId, () => {
          const current = this.eligible(record);
          return current?.userId === meta.userId && current.epoch === meta.epoch;
        });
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
