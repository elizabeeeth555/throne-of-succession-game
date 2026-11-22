import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { BattleScreen } from "../app/BattleScreen";
import { createBattle } from "../battle";
import { BattleDialog } from "./BattleDialog";
import { BattlePanel } from "./BattlePanel";

const noop = () => {};
const noopColor = () => {};

describe("画面の最小スモークテスト", () => {
  it("戦闘画面に双方のHP・手札・マナ・終了操作を表示する", () => {
    const html = renderToStaticMarkup(createElement(BattleScreen, { onSettings: () => {}, onExit: () => {}, onObserve: () => {} }));
    expect(html).toContain("THE KING / ボス");
    expect(html).toContain("CHALLENGER / 自分");
    expect(html).toContain("マナ袋（残り）");
    expect(html).toContain("マナプール /");
    expect(html).toContain("ターン終了");
    expect(html).toContain('class="battle-settings"');
    expect(html).toContain("⚙ 設定");
    expect(html).toContain("次カードのダメージ・バリア＋6");
    expect(html).not.toContain("次の効果 ×2");
    expect(html).not.toContain("数値効果を2倍");
  });

  it("相手のカードも閲覧可能で、自分のターン終了は有効", () => {
    const state = createBattle(4);
    const view = (side: "player" | "boss") =>
      renderToStaticMarkup(createElement(BattlePanel, {
        state, side, active: true, dialogOpen: false,
        onOpenDialog: noop, onInspect: noop,
      }));
    expect(view("boss")).not.toContain("ターン終了");
    expect(view("player")).toContain('<button class="gold">ターン終了</button>');
  });

  it("保存画面と増幅画面で必要マナ数を検証し、確定状態を表示する", () => {
    const state = createBattle(4);
    state.player.mana = [
      { id: 100, color: "yellow", old: false },
      { id: 101, color: "red", old: false },
    ];
    const view = (dialog: "save" | "amplify", selected: number[]) =>
      renderToStaticMarkup(createElement(BattleDialog, {
        state, dialog, selected, color: "red", onSelectMana: noop,
        onChangeColor: noopColor, onClose: noop, onConfirm: noop,
        onRestart: noop, onExit: noop,
      }));
    expect(view("save", [])).toContain("0個保存して終了");
    expect(view("amplify", [])).toContain('class="gold" disabled="">確定</button>');
    expect(view("amplify", [100, 101])).toContain('class="gold">確定</button>');
  });

  it("決着後は結果と再戦操作を表示する", () => {
    const state = createBattle(4);
    state.result = "player";
    const html = renderToStaticMarkup(createElement(BattleDialog, {
      state, dialog: null, selected: [], color: "red",
      onSelectMana: noop, onChangeColor: noopColor,
      onClose: noop, onConfirm: noop, onRestart: noop, onExit: noop,
    }));
    expect(html).toContain("勝利 — 王座はあなたに");
    expect(html).toContain("もう一度");
    expect(html).toContain("メニューに戻る");
  });
});
