import type { Battle } from "../battle";
import { applyBattleAction, type BattleAction } from "../app/applyBattleAction";
import {
  initialEvents,
  transitionEvents,
  type BattleRecord,
  type DraftEvent,
  type TelemetryEvent,
} from "./events";
import type { LogStorage } from "./storage";
export interface RecorderEnvironment {
  id: () => string;
  now: () => number;
  save: (record: BattleRecord) => void;
  notify: (message: string) => void;
  sessionId: string;
  buildId: string;
}
export class BattleRecorder {
  record: BattleRecord;
  private started: number;
  private lastTime: number;
  private clockValid = true;
  private sequence = 0;
  constructor(
    state: Battle,
    seed: number,
    private env: RecorderEnvironment,
  ) {
    this.started = env.now();
    this.lastTime = this.started;
    this.record = {
      schema_version: 1,
      battle_id: env.id(),
      session_id: env.sessionId,
      events: [],
      issues: [],
    };
    this.attempt(() =>
      this.append(
        initialEvents(
          state,
          seed,
          env.buildId,
          new Date(this.started).toISOString(),
        ),
        this.started,
      ),
    );
  }
  private attempt(work: () => void) {
    try {
      work();
    } catch {
      this.record.issues.push("イベント生成失敗・欠損あり");
      this.env.notify("計測イベントを生成できませんでした。戦闘は継続します。");
    }
    try {
      this.env.save(this.record);
    } catch {
      this.env.notify(
        "計測ログを保存できませんでした。ログ出力で未保存分の回収を試せます。",
      );
    }
  }
  private append(drafts: DraftEvent[], time: number) {
    for (const draft of drafts) {
      // ID生成失敗時も採番を巻き戻さず、次のイベントから欠番として検出させる。
      const sequence = ++this.sequence;
      const event = {
        ...structuredClone(draft),
        schema_version: 1,
        event_id: this.env.id(),
        session_id: this.env.sessionId,
        battle_id: this.record.battle_id,
        sequence,
        occurred_at: new Date(time).toISOString(),
      } as TelemetryEvent;
      this.record.events.push(event);
    }
  }
  transition(before: Battle, after: Battle) {
    if (before === after) return;
    this.attempt(() => {
      const time = this.env.now();
      if (!Number.isFinite(time) || time < this.lastTime) {
        this.clockValid = false;
        this.record.issues.push("時計が逆行・不正");
      }
      this.lastTime = time;
      this.append(
        transitionEvents(
          before,
          after,
          this.clockValid && time >= this.started ? time - this.started : null,
        ),
        time,
      );
    });
  }
}
// 確定状態を同期的に所有する。Reactのrender/updaterから保存を呼ばない。
export class BattleController {
  private recorder: BattleRecorder | undefined;
  constructor(
    public state: Battle,
    seed: number,
    private env: RecorderEnvironment,
  ) {
    this.startRecorder(seed);
  }
  private startRecorder(seed: number) {
    try {
      this.recorder = new BattleRecorder(this.state, seed, this.env);
    } catch {
      this.recorder = undefined;
      this.env.notify("計測を開始できませんでした。戦闘は継続します。");
    }
  }
  dispatch(action: BattleAction, expected: Battle = this.state): Battle {
    if (expected !== this.state) return this.state;
    const before = this.state;
    this.state = applyBattleAction(before, action);
    this.recorder?.transition(before, this.state);
    return this.state;
  }
  restart(state: Battle, seed: number) {
    this.state = state;
    this.startRecorder(seed);
    return state;
  }
  deleteLogs(store: LogStorage) {
    store.clear();
    this.recorder = undefined;
    this.env.notify(
      "保存済みログを削除しました。次の再戦から記録を再開します。",
    );
  }
}
