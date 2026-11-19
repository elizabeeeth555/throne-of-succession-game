import "../styles/telemetry.css";
import { useBattle } from "./useBattle";
import { RULES, type Battle } from "../battle";
import { BattlePanel } from "../ui/BattlePanel";
import { BattleDialog } from "../ui/BattleDialog";

function turnDescription(state: Battle): string {
  if (state.result) return "戦闘終了";
  if (state.turn === "player") return "あなたの行動";
  if (state.phase === "drawing") return "ボス：抽選完了 → 行動待機";
  return "ボスの行動";
}

export function App() {
  const {
    telemetryNotice,
    dismissTelemetryNotice,
    exportLogs,
    deleteLogs,
    battle: s,
    dialog,
    selected,
    color,
    active,
    openDialog,
    closeDialog,
    chooseMana,
    setColor,
    playCard,
    confirmDialog,
    restart,
  } = useBattle();
  return (
    <main>
      <header>
        <b>♛ 継戦の王座</b>
        <span>MANA BATTLE / PoC 01</span>
        <span>
          第 {s.round} ターン · {turnDescription(s)}
        </span>
      </header>
      <BattlePanel
        state={s}
        side="boss"
        active={active}
        dialogOpen={!!dialog}
        onOpenDialog={openDialog}
        onPlay={playCard}
      />
      <section className="arena">
        <div className="arch" />
        <div className="king" aria-label="王の仮立ち絵">
          <div className="crown">♛</div>
          <div className="face">♜</div>
          <div className="robe">王</div>
        </div>
        <div className="caption">
          <small>THE THRONE OF SUCCESSION</small>
          <h1>
            王を討て。
            <br />
            そして、王となれ。
          </h1>
          <p>公開された袋を読み、次の一手を残す。</p>
        </div>
        <details className="telemetry-tools">
          <summary>計測（開発者用）</summary>
          <p>このブラウザ内だけに自動保存します。外部送信はありません。</p>
          <button onClick={exportLogs}>ログを出力</button>
          <button onClick={deleteLogs}>保存済みログを削除</button>
        </details>
        <details className="log">
          <summary>戦闘ログ</summary>
          {s.log.map((l, i) => (
            <div key={i}>{l}</div>
          ))}
        </details>
      </section>
      <BattlePanel
        state={s}
        side="player"
        active={active}
        dialogOpen={!!dialog}
        onOpenDialog={openDialog}
        onPlay={playCard}
      />
      <footer>
        カードを選んで即時使用。持ち越しマナを優先消費。保存は「ターン終了」から。増幅は次カードのダメージ・バリア＋{RULES.amplification}
        / 迎撃は待機中の累計上限。
      </footer>
      {telemetryNotice && (
        <aside className="telemetry-notice" role="status">
          {telemetryNotice}
          <button onClick={dismissTelemetryNotice}>閉じる</button>
        </aside>
      )}
      {(dialog || s.result) && (
        <BattleDialog
          state={s}
          dialog={dialog}
          selected={selected}
          color={color}
          onSelectMana={chooseMana}
          onChangeColor={setColor}
          onClose={closeDialog}
          onConfirm={confirmDialog}
          onRestart={restart}
        />
      )}
    </main>
  );
}
