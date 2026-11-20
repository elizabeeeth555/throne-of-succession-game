import { useEffect, useState, useSyncExternalStore } from "react";
import { collector } from "../telemetry/remote/browser";
import { REMOTE_PREFIX } from "../telemetry/remote/collector";
import { BattleScreen } from "./BattleScreen";
import { TopScreen } from "../ui/TopScreen";
import { ConsentModal } from "../ui/ConsentModal";
import "../styles/consent.css";

export function App() {
  const [screen, setScreen] = useState<"top" | "battle">("top");
  const [settings, setSettings] = useState(false);
  const [ready, setReady] = useState(false);
  const state = useSyncExternalStore(collector.subscribe, collector.snapshot, collector.snapshot);
  useEffect(() => {
    // 初回未回答の判定はローカルのみ。同意者の確認や保留要求は非同期で行う。
    void collector.refresh();
    setReady(true);
    const online = () => { void collector.refresh(); };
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
  return <>
    {screen === "top" ? <TopScreen
      canStart={ready && state.answered}
      onStart={() => { if (ready && state.answered) setScreen("battle"); }}
      onSettings={() => setSettings(true)}
      status={state.message}
    /> : <BattleScreen onSettings={() => setSettings(true)} onObserve={observe} />}
    {(first || settings) && <ConsentModal
      initial={first}
      state={state}
      onClose={() => setSettings(false)}
      onDecline={() => { void collector.decline(); setSettings(false); }}
      onChange={(enabled, remove) => {
        void collector.change(enabled, remove);
        if (first) setSettings(true);
      }}
    />}
  </>;
}
const observe: Parameters<typeof BattleScreen>[0]["onObserve"] = (record, newBattle) => collector.observe(record, newBattle);
