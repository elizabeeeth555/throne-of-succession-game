import { useEffect, useState } from "react";
import {
  CARDS, COLORS, bossStep, convert, createBattle, endTurn, play,
  type Color,
} from "../battle";

export type DialogMode = "save" | "convert" | "amplify";

export function useBattle() {
  const [battle, setBattle] = useState(() => createBattle());
  const [dialog, setDialog] = useState<DialogMode | null>(null);
  const [selected, setSelected] = useState<number[]>([]);
  const [color, setColor] = useState<Color>(COLORS[0]);
  const active = battle.turn === "player" && !battle.result;

  useEffect(() => {
    if (battle.turn !== "boss" || battle.result) return;
    const timer = setTimeout(() => {
      // ボスAIの仮想試行ではなく、確定した遷移結果だけを画面状態に反映する。
      setBattle((current) => (current === battle ? bossStep(current) : current));
    }, battle.phase === "drawing" ? 1100 : 750);
    return () => clearTimeout(timer);
  }, [battle]);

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
      if (previous.includes(id)) return previous.filter((value) => value !== id);
      return previous.length < 2 ? [...previous, id] : previous;
    });
  }

  function playCard(index: number) {
    if (CARDS[index]?.id === "amplify") {
      openDialog("amplify");
      return;
    }
    setBattle((current) => play(current, index));
  }

  function confirmDialog() {
    if (!dialog) return;
    setBattle((current) => {
      if (dialog === "save") return endTurn(current, selected);
      if (dialog === "amplify") {
        const index = CARDS.findIndex((card) => card.id === "amplify");
        return play(current, index, selected);
      }
      return convert(current, selected[0], color);
    });
    closeDialog();
  }

  function restart() {
    setBattle(createBattle());
    closeDialog();
  }

  return {
    battle, dialog, selected, color, active,
    openDialog, closeDialog, chooseMana, setColor, playCard, confirmDialog, restart,
  };
}
