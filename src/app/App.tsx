import { DeckExchange } from "../ui/DeckExchange";
import { exchangeCard, skipExchange } from "../deckbuilding";
import { buildingDeck } from "../battle/buildingRules";
import "../styles/deckbuilding.css";
import { StyleDetail } from "../ui/StyleDetail";
import {
  newRun,
  chooseStyle,
  settleRun,
  nextHero,
  previewStyle,
  backToStyles,
  canChooseStyle,
} from "../run";
import { STYLES, type Style } from "../battle/rules";
import { useEffect, useState, useSyncExternalStore } from "react";
import { collector } from "../telemetry/remote/browser";
import { REMOTE_PREFIX } from "../telemetry/remote/collector";
import { BattleScreen } from "./BattleScreen";
import { TopScreen } from "../ui/TopScreen";
import { ConsentModal } from "../ui/ConsentModal";
import "../styles/consent.css";
import "../styles/m2.css";

export function App() {
  const [screen, setScreen] = useState<
    "top" | "select" | "detail" | "exchange" | "battle" | "result"
  >("top");
  const [run, setRun] = useState(() => newRun(Date.now(), true));
  const [settings, setSettings] = useState(false);
  const [initialAgreement, setInitialAgreement] = useState(false);
  const [ready, setReady] = useState(false);
  const state = useSyncExternalStore(
    collector.subscribe,
    collector.snapshot,
    collector.snapshot,
  );
  useEffect(() => {
    // 初回未回答の判定はローカルのみ。同意者の確認や保留要求は非同期で行う。
    void collector.refresh();
    setReady(true);
    const online = () => {
      void collector.refresh();
    };
    const storage = (e: StorageEvent) => {
      if (e.key === null || e.key.startsWith(REMOTE_PREFIX)) online();
    };
    window.addEventListener("online", online);
    window.addEventListener("storage", storage);
    return () => {
      window.removeEventListener("online", online);
      window.removeEventListener("storage", storage);
    };
  }, []);
  const first = ready && !state.answered;
  // change()は同意確定前にansweredをtrueにする。初回画面は成功確認まで保持する。
  const initial = first || initialAgreement;
  return (
    <>
      {screen === "top" ? (
        <TopScreen
          canStart={ready && state.answered}
          onStart={() => {
            if (ready && state.answered) {
              setRun(newRun(Date.now(), true));
              setScreen("select");
            }
          }}
          onSettings={() => setSettings(true)}
          status={state.message}
        />
      ) : screen === "select" ? (
        <main className="top-screen">
          <h1>英雄 {run.hero} の流派</h1>
          <p>
            王 {run.king.name} ／ 第{run.wins + 1}戦
          </p>
          {(Object.keys(STYLES) as Style[]).map((style) => (
            <button
              key={style}
              disabled={!canChooseStyle(run, style)}
              onClick={() => {
                const next = previewStyle(run, style);
                if (next !== run) {
                  setRun(next);
                  setScreen("detail");
                }
              }}
            >
              {style}：
              {buildingDeck(style)
                .map((c) => c.name)
                .join("・")}
            </button>
          ))}
        </main>
      ) : screen === "detail" ? (
        <StyleDetail
          style={run.selectedStyle!}
          building
          hero={run.hero}
          canConfirm={canChooseStyle(run, run.selectedStyle!)}
          onBack={() => {
            setRun(backToStyles(run));
            setScreen("select");
          }}
          onConfirm={(choice) => {
            const next = chooseStyle(run, run.selectedStyle!, choice);
            if (next !== run) {
              setRun(next);
              setScreen(next.phase === "exchange" ? "exchange" : "battle");
            }
          }}
        />
      ) : screen === "exchange" ? (
        <DeckExchange
          key={`${run.wins}-${run.exchangesLeft}`}
          run={run}
          onExchange={(incoming, outgoing) => {
            const next = exchangeCard(run, incoming, outgoing);
            setRun(next);
            if (next.phase === "battle") setScreen("battle");
          }}
          onSkip={() => {
            const next = skipExchange(run);
            setRun(next);
            if (next.phase === "battle") setScreen("battle");
          }}
        />
      ) : screen === "result" ? (
        <main className="top-screen">
          {run.phase === "inherit" ? (
            <>
              <p>
                {run.champion!.name}は{run.king.name}を倒し、新たな王となった。
              </p>
              <p>次の英雄は、{run.hero}。</p>
              <button
                onClick={() => {
                  setRun(nextHero(run));
                  setScreen("select");
                }}
              >
                次なる英雄{run.hero}の物語へ
              </button>
            </>
          ) : (
            <>
              <p>
                {run.wins === 3
                  ? "3戦すべてに勝利した。3つの流派を巡る物語は、ここでひと区切り。"
                  : run.result === "draw"
                    ? "引き分け。物語は終了した。"
                    : "英雄は敗れた。物語は終了した。"}
              </p>
              <button onClick={() => setScreen("top")}>
                新しいランを始める
              </button>
            </>
          )}
        </main>
      ) : (
        <BattleScreen
          key={run.wins}
          config={{ player: run.champion!, boss: run.king }}
          onFinish={(result) => {
            setRun(settleRun(run, result));
            setScreen("result");
          }}
          onSettings={() => setSettings(true)}
          onExit={() => setScreen("top")}
          settingsOpen={settings}
          onObserve={observe}
        />
      )}

      {(initial || settings) && (
        <ConsentModal
          initial={initial}
          state={state}
          onClose={() => setSettings(false)}
          onDecline={() => {
            void collector.decline();
            setInitialAgreement(false);
            setSettings(false);
          }}
          onChange={(enabled, remove) => {
            if (initial) setInitialAgreement(true);
            void collector.change(enabled, remove).then(() => {
              // 初回・設定画面のどちらからでも、同意成功時のみ閉じる。
              // 同意の失敗・停止・削除では操作結果を表示したままにする。
              const current = collector.snapshot();
              if (enabled && !remove && current.enabled && !current.pending) {
                setInitialAgreement(false);
                setSettings(false);
              }
            });
          }}
        />
      )}
    </>
  );
}
const observe: Parameters<typeof BattleScreen>[0]["onObserve"] = (
  record,
  newBattle,
) => collector.observe(record, newBattle);
