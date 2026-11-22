import { useEffect, useState, useRef } from "react";
import { deckOf, COLORS, createBattle, type Color } from "../battle";
import {
  applyBattleAction as applyWithoutTelemetry,
  type BattleAction,
} from "./applyBattleAction";
import { BattleController } from "../telemetry/recorder";
import {
  browserLogs,
  buildId,
  downloadLogs,
  tabSession,
} from "../telemetry/browser";

export type DialogMode = "save" | "convert" | "amplify";

export function useBattle(
  onObserve: (
    record: import("../telemetry/events").BattleRecord,
    newBattle: boolean,
  ) => void,
  paused = false,
  config?: Parameters<typeof createBattle>[1],
) {
  const [initial] = useState(() => {
    const seed = Date.now();
    return { seed, state: createBattle(seed, config) };
  });
  const [battle, setBattle] = useState(initial.state);
  const [telemetryNotice, setTelemetryNotice] = useState("");
  const controller = useRef<BattleController | null>(null);
  useEffect(() => {
    // StrictModeのeffect再実行でも同じ確定戦闘を再登録しない。
    if (controller.current) return;
    const bundle = browserLogs.exportBundle();
    if (
      bundle.errors.length ||
      bundle.corrupt_records.length ||
      bundle.battles.some((b) => b.errors.length)
    )
      setTelemetryNotice(
        "保存済み計測ログに読込エラー・破損・欠損があります。出力で詳細を確認できます。",
      );
    const seen = new Set<string>();
    try {
      controller.current = new BattleController(initial.state, initial.seed, {
        id: () => crypto.randomUUID(),
        now: () => Date.now(),
        sessionId: tabSession(setTelemetryNotice),
        buildId,
        save: (record) => {
          const newBattle = !seen.has(record.battle_id);
          seen.add(record.battle_id);
          try {
            browserLogs.save(record);
          } finally {
            // 通信側の例外をTEL-001の保存・戦闘へ伝播させない。
            try {
              onObserve(record, newBattle);
            } catch {
              setTelemetryNotice(
                "外部計測を開始できません。戦闘は継続できます。",
              );
            }
          }
        },
        notify: setTelemetryNotice,
      });
    } catch {
      setTelemetryNotice("計測の初期化に失敗しました。戦闘は継続できます。");
    }
  }, [initial, onObserve]);
  function commit(action: BattleAction, expected?: typeof battle) {
    if (controller.current)
      setBattle(controller.current.dispatch(action, expected));
    else setBattle((current) => applyWithoutTelemetry(current, action));
  }
  const [effectCard, setEffectCard] = useState<number | null>(null);
  const [dialog, setDialog] = useState<DialogMode | null>(null);
  const [selected, setSelected] = useState<number[]>([]);
  const [color, setColor] = useState<Color>(COLORS[0]);
  const active = battle.turn === "player" && !battle.result;

  useEffect(() => {
    if (paused || battle.turn !== "boss" || battle.result) return;
    const timer = setTimeout(
      () => {
        commit({ type: "boss-step" }, battle);
      },
      battle.phase === "drawing" ? 1100 : 750,
    );
    return () => clearTimeout(timer);
  }, [battle, paused]);

  function openDialog(next: DialogMode) {
    setDialog(next);
    setSelected([]);
  }

  function closeDialog() {
    setDialog(null);
    setSelected([]);
  }

  function chooseMana(id: number) {
    setSelected((previous) => {
      if (dialog === "convert") return [id];
      if (previous.includes(id))
        return previous.filter((value) => value !== id);
      return previous.length < 2 ? [...previous, id] : previous;
    });
  }

  function playCard(index: number) {
    if (battle.player.deck) {
      setEffectCard(index);
      return;
    }
    if (deckOf(battle)[index]?.id === "amplify") {
      openDialog("amplify");
      return;
    }
    commit({ type: "play-card", cardIndex: index });
  }

  function confirmDialog() {
    if (!dialog) return;
    if (dialog === "save") commit({ type: "end-turn", manaIds: selected });
    else if (dialog === "amplify")
      commit({
        type: "play-card",
        cardIndex: deckOf(battle).findIndex((card) => card.id === "amplify"),
        selectedMana: selected,
      });
    else commit({ type: "convert-mana", manaId: selected[0], color });
    closeDialog();
  }

  function restart() {
    const seed = Date.now(),
      state = createBattle(seed, config);
    setBattle(
      controller.current ? controller.current.restart(state, seed) : state,
    );
    closeDialog();
  }

  return {
    telemetryNotice,
    dismissTelemetryNotice: () => setTelemetryNotice(""),
    exportLogs: () => downloadLogs(setTelemetryNotice),
    deleteLogs: () => {
      if (
        !window.confirm(
          "保存済みの全戦闘ログを削除しますか？この戦闘の記録は停止し、次の再戦から再開します。",
        )
      )
        return;
      try {
        if (controller.current) controller.current.deleteLogs(browserLogs);
        else browserLogs.clear();
      } catch {
        setTelemetryNotice(
          "ログを削除できませんでした。一部が残っている可能性があります。",
        );
      }
    },
    effectCard,
    closeEffect: () => setEffectCard(null),
    confirmEffect: (
      ids: number[],
      options: import("../battle/types").EffectChoice,
    ) => {
      if (effectCard !== null)
        commit({
          type: "play-card",
          cardIndex: effectCard,
          selectedMana: ids,
          options,
        });
      setEffectCard(null);
    },
    battle,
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
  };
}
