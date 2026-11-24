import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { createBattle } from "../battle/engine";
import { CARDS, styleDeck } from "../battle/rules";
import { CardHand } from "./CardHand";
import { BattlePanel } from "./BattlePanel";
import { CardDetail, effectDescription } from "./CardDetail";
import { EffectDialog } from "./EffectDialog";
import { StyleDetail } from "./StyleDetail";

const noop = () => {};
const anchor = { isConnected: false, focus: noop };

it.each(["player", "boss"] as const)(
  "%sの反撃残量表示は待機属性にかかわらずcounterの値を保つ",
  (side) => {
    const state = createBattle(7);
    state[side].counter = 5;
    for (const piercing of [false, true]) {
      state[side].counterIgnoresBarrier = piercing;
      const html = renderToStaticMarkup(
        createElement(BattlePanel, {
          state,
          side,
          active: false,
          dialogOpen: false,
          onOpenDialog: noop,
          onInspect: noop,
        }),
      );
      expect(html).toContain("迎撃残量 5");
    }
  },
);

describe("D-8の共通カード表示", () => {
  it.each(["player", "boss"] as const)(
    "%sの護壁解放は赤＋任意・赤枠、迎撃は青＋任意・青枠",
    (side) => {
      const state = createBattle(7);
      state[side].deck = styleDeck("護");
      const html = renderToStaticMarkup(
        createElement(CardHand, {
          state,
          side,
          active: true,
          dialogOpen: false,
          onInspect: noop,
        }),
      );
      const shield = html.match(
        /<button[^>]*class="[^"]*barrierRelease[^>]*>.*?<\/button>/,
      )![0];
      expect(shield).toContain("barrierRelease red");
      expect(shield).toContain("<span>赤＋任意</span>");
      const intercept = html.match(
        /<button[^>]*class="[^"]*intercept[^>]*>.*?<\/button>/,
      )![0];
      expect(intercept).toContain("intercept blue");
      expect(intercept).toContain("青＋任意");
      expect(intercept).toContain("バリア 6 / 反撃 8");
    },
  );
  it("詳細・流派一覧は貫通反撃と赤コストを表示し、M1の説明は維持する", () => {
    const deck = styleDeck("護");
    for (const card of deck.filter((c) =>
      ["intercept", "barrierRelease", "barrierExtension"].includes(c.id),
    )) {
      const html = renderToStaticMarkup(
        createElement(CardDetail, {
          card,
          anchor,
          canUse: false,
          onClose: noop,
        }),
      );
      if (card.id === "intercept") {
        expect(html).toContain('aria-label="青マナ1個"');
        expect(html).toContain('aria-label="任意マナ1個"');
        expect(html).toContain("バリア6");
        expect(html).toContain("相手のバリアを消費せずHPへ直接適用");
        expect(html).toContain("累計8");
        expect(html).toContain("反撃による反撃は発生しない");
        expect(html).toContain("次の自ターン開始時に失効");
        expect(html).toContain("結界展延で持ち越す場合を除き");
      } else if (card.id === "barrierRelease") {
        expect(html.match(/aria-label="赤マナ1個"/g)).toHaveLength(1);
        expect(html.match(/aria-label="任意マナ1個"/g)).toHaveLength(1);
        expect(html).not.toContain('aria-label="青マナ1個"');
        expect(html).toContain("バリア0なら0ダメージ");
        expect(html).toContain("上限なし");
      } else {
        expect(html).toContain('aria-label="黄マナ1個"');
        expect(html).toContain("次の相手ターン終了時");
        expect(html).toContain("迎撃待機は延長しない");
        expect(html).toContain("次の自ターンで再使用");
      }
    }
    const list = renderToStaticMarkup(
      createElement(StyleDetail, {
        style: "護",
        hero: "英雄",
        canConfirm: true,
        onConfirm: noop,
        onBack: noop,
      }),
    );
    expect(list).toContain('class="card barrierRelease red"');
    expect(list).toContain('class="card barrierExtension yellow"');
    expect(list).not.toContain("盾打");
    expect(list).not.toContain("<h2>増幅</h2>");
    expect(list).toContain("相手のバリアを消費せずHPへ直接適用");
    const m1 = effectDescription(CARDS.find((c) => c.id === "intercept")!);
    expect(m1).toContain("バリア8");
    expect(m1).toContain("反撃にも相手のバリアが作用し、");
    expect(m1).not.toContain("直接適用");
  });
  it("青＋黄を選べる迎撃UIと赤＋青の護壁解放UIは、閲覧で戦闘を変更しない", () => {
    const state = createBattle(7);
    state.player.deck = styleDeck("護");
    state.player.mana = [
      { id: 100, color: "blue", old: false },
      { id: 101, color: "yellow", old: true },
      { id: 102, color: "red", old: false },
      { id: 103, color: "blue", old: false },
    ];
    const before = structuredClone(state);
    for (const index of [2, 3, 4]) {
      const html = renderToStaticMarkup(
        createElement(EffectDialog, {
          state,
          index,
          onCancel: noop,
          onConfirm: noop,
        }),
      );
      expect(html).toContain('aria-pressed="true"');
      expect(html).toContain(">確定</button>");
      expect(html).not.toContain('disabled="">確定</button>');
      expect(html).toContain("#101 持越");
      expect(html).toContain("キャンセル");
    }
    expect(state).toEqual(before);
  });
});

it.each(["player", "boss"] as const)(
  "%sの展延待機は既存のバリア・迎撃残量と独立して表示し、専用ゲージを増やさない",
  (side) => {
    const state = createBattle(7);
    state[side].deck = styleDeck("護");
    state[side].barrier = 16;
    state[side].counter = 8;
    const view = () =>
      renderToStaticMarkup(
        createElement(BattlePanel, {
          state,
          side,
          active: false,
          dialogOpen: false,
          onOpenDialog: noop,
          onInspect: noop,
        }),
      );
    expect(view()).not.toContain("展延待機");
    state[side].barrierCarry = true;
    const html = view();
    expect(html).toContain("バリア 16 · 迎撃残量 8");
    expect(html).toContain("展延待機");
    expect(html).toContain("迎撃待機は延長しない");
    expect(html.match(/<meter/g)).toHaveLength(1);
    state[side].barrierCarry = false;
    expect(view()).not.toContain("展延待機");
  },
);
