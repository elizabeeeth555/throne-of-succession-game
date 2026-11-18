import { useEffect, useState } from "react";
import {
  CARDS, COLORS, createBattle,
  type Color,
} from "../battle";
import { applyBattleAction } from "./applyBattleAction";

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
      // Reactの状態更新関数は再実行され得る。ここに計測・保存などの副作用を加えない。
      setBattle((current) => (current === battle ? applyBattleAction(current, { type: "boss-step" }) : current));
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
    setBattle((current) => applyBattleAction(current, { type: "play-card", cardIndex: index }));
  }

  function confirmDialog() {
    if (!dialog) return;
    setBattle((current) => {
      if (dialog === "save") return applyBattleAction(current, { type: "end-turn", manaIds: selected });
      if (dialog === "amplify") {
        const index = CARDS.findIndex((card) => card.id === "amplify");
        return applyBattleAction(current, { type: "play-card", cardIndex: index, selectedMana: selected });
      }
      return applyBattleAction(current, { type: "convert-mana", manaId: selected[0], color });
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
