import "../styles/telemetry.css";
import { useState } from "react";
import { CardDetail } from "../ui/CardDetail";
import { useBattle } from "./useBattle";
import { CARDS, RULES, canPlay, type Side, type Battle } from "../battle";
import { BattlePanel } from "../ui/BattlePanel";
import { BattleDialog } from "../ui/BattleDialog";

function turnDescription(state: Battle): string {
  if (state.result) return "戦闘終了";
  if (state.turn === "player") return "あなたの行動";
  if (state.phase === "drawing") return "ボス：抽選完了 → 行動待機";
  return "ボスの行動";
}

export function BattleScreen({ onSettings, onObserve }: {
  onSettings: () => void;
  onObserve: (record: import("../telemetry/events").BattleRecord, newBattle: boolean) => void;
}) {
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
  } = useBattle(onObserve);
  const [detail, setDetail] = useState<{
    side: Side;
    index: number;
    anchor: HTMLButtonElement;
  } | null>(null);
  function inspectCard(side: Side, index: number, anchor: HTMLButtonElement) {
    if (dialog || s.result) return;
    setDetail({ side, index, anchor });
  }
  function useInspectedCard() {
    if (
      !detail ||
      detail.side !== "player" ||
      !active ||
      dialog ||
      !canPlay(s, detail.index)
    )
      return;
    setDetail(null);
    playCard(detail.index);
  }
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
        onInspect={(index, anchor) => inspectCard("boss", index, anchor)}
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
          <p>端末内に自動保存します。外部送信はデータ収集設定で確認できます。</p>
          <button onClick={onSettings}>データ収集設定</button>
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
        onInspect={(index, anchor) => inspectCard("player", index, anchor)}
      />
      <footer>
        カード詳細の「使用する」で発動。持ち越しマナを優先消費。保存は「ターン終了」から。増幅は次カードのダメージ・バリア＋
        {RULES.amplification}/ 迎撃は待機中の累計上限。
      </footer>
      {detail && (
        <CardDetail
          key={`${detail.side}-${detail.index}`}
          card={CARDS[detail.index]}
          anchor={detail.anchor}
          canUse={
            detail.side === "player" &&
            active &&
            !dialog &&
            canPlay(s, detail.index)
          }
          onUse={detail.side === "player" ? useInspectedCard : undefined}
          onClose={() => setDetail(null)}
        />
      )}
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
