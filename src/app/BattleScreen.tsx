import "../styles/telemetry.css";
import { useEffect, useRef, useState } from "react";
import { CardDetail } from "../ui/CardDetail";
import { useBattle } from "./useBattle";
import { deckOf, RULES, canPlay, type Side, type Battle } from "../battle";
import { BattlePanel } from "../ui/BattlePanel";
import { EffectDialog } from "../ui/EffectDialog";
import { BattleDialog } from "../ui/BattleDialog";

function turnDescription(state: Battle): string {
  if (state.result) return "戦闘終了";
  if (state.turn === "player") return "あなたの行動";
  if (state.phase === "drawing") return "ボス：抽選完了 → 行動待機";
  return "ボスの行動";
}

export function BattleScreen({
  onSettings,
  onExit,
  settingsOpen = false,
  onObserve,
  config,
  onFinish,
}: {
  config?: Parameters<typeof import("../battle").createBattle>[1];
  onFinish?: (result: NonNullable<Battle["result"]>) => void;
  onSettings: () => void;
  onExit: () => void;
  settingsOpen?: boolean;
  onObserve: (
    record: import("../telemetry/events").BattleRecord,
    newBattle: boolean,
  ) => void;
}) {
  const [menuOpen, setMenuOpen] = useState(false);
  const {
    effectCard,
    closeEffect,
    confirmEffect,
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
  } = useBattle(onObserve, menuOpen || settingsOpen, config);
  const finished = useRef(false);
  useEffect(() => {
    if (s.result && onFinish && !finished.current) {
      finished.current = true;
      onFinish(s.result);
    }
  }, [s.result, onFinish]);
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
  function leaveBattle() {
    if (
      !s.result &&
      !window.confirm(
        "戦闘を中断してメニューに戻りますか？戦闘ログは残ります。",
      )
    )
      return;
    setMenuOpen(false);
    setDetail(null);
    onExit();
  }
  function startOver() {
    if (
      !s.result &&
      !window.confirm(
        "現在の戦闘を中断して最初からやりなおしますか？戦闘ログは残ります。",
      )
    )
      return;
    setMenuOpen(false);
    setDetail(null);
    restart();
  }
  return (
    <main>
      <header>
        <b>♛ 継戦の王座</b>
        <span>MANA BATTLE / PoC 01</span>
        <span>
          第 {s.round} ターン · {turnDescription(s)}
        </span>
        <button
          className="battle-settings"
          onClick={() => {
            setDetail(null);
            setMenuOpen(true);
          }}
        >
          ⚙ 設定
        </button>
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
        {import.meta.env.DEV && (
          <details className="telemetry-tools">
            <summary>計測（開発者用）</summary>
            <p>
              端末内に自動保存します。外部送信はデータ収集設定で確認できます。
            </p>
            <button onClick={onSettings}>データ収集設定</button>
            <button onClick={exportLogs}>ログを出力</button>
            <button onClick={deleteLogs}>保存済みログを削除</button>
          </details>
        )}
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
        カード詳細の「使用する」で発動。保存は「ターン終了」から。
        {s.player.building
          ? "増幅は次の正の基礎直接ダメージ×1.5（次の自ターン終了まで）。白は支払い色を選択。"
          : `持ち越しマナを優先消費。増幅は次カードのダメージ・バリア＋${RULES.amplification}。`}
        迎撃は待機中の累計上限。
      </footer>
      {menuOpen && !dialog && !s.result && (
        <div className="overlay">
          <section
            className="modal battle-menu"
            role="dialog"
            aria-modal="true"
            aria-label="戦闘メニュー"
          >
            <div className="battle-menu-heading">
              <h2>戦闘メニュー</h2>
              <button
                aria-label="戦闘メニューを閉じる"
                onClick={() => setMenuOpen(false)}
              >
                ×
              </button>
            </div>
            <div className="battle-menu-actions">
              <button onClick={leaveBattle}>メニューに戻る</button>
              <button onClick={startOver}>戦闘をやりなおす</button>
              <button
                className="battle-menu-secondary"
                onClick={() => {
                  setMenuOpen(false);
                  onSettings();
                }}
              >
                データ収集設定
              </button>
            </div>
          </section>
        </div>
      )}
      {detail && (
        <CardDetail
          key={`${detail.side}-${detail.index}`}
          card={deckOf(s, detail.side)[detail.index]}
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
      {effectCard !== null && (
        <EffectDialog
          state={s}
          index={effectCard}
          onCancel={closeEffect}
          onConfirm={confirmEffect}
        />
      )}
      {s.result && onFinish && (
        <div className="overlay">
          <section className="modal">
            <h2>
              {s.result === "player"
                ? "勝利"
                : s.result === "draw"
                  ? "引き分け"
                  : "敗北"}
            </h2>
            <button onClick={() => onFinish(s.result!)}>結果へ</button>
          </section>
        </div>
      )}
      {(dialog || (s.result && !onFinish)) && (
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
          onExit={leaveBattle}
        />
      )}
    </main>
  );
}
