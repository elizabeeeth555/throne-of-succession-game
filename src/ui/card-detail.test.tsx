import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { CARDS, createBattle, endTurn, finishDrawing } from "../battle";
import { CardDetail } from "./CardDetail";
import { CardHand } from "./CardHand";
import { ManaPanel } from "./ManaPanel";

const noop = () => {};
const anchor = { isConnected: false, focus: noop };

describe("UI-003 固定情報のカード詳細", () => {
  it.each(["player", "boss"] as const)(
    "%sの使用済み・マナ不足の5枚も詳細を閲覧できる",
    (side) => {
      const state = createBattle(1);
      state[side].mana = [];
      state[side].used = [0, 1, 2, 3, 4];
      const html = renderToStaticMarkup(
        createElement(CardHand, {
          state,
          side,
          active: false,
          dialogOpen: false,
          onInspect: noop,
        }),
      );
      expect(html.match(/aria-haspopup="dialog"/g)).toHaveLength(5);
      expect(html).not.toContain('disabled=""');
      expect(html.match(/使用済/g)).toHaveLength(5);
    },
  );

  it.each(CARDS)(
    "$nameは名前・色付きコスト・固定効果だけを表示する",
    (card) => {
      const html = renderToStaticMarkup(
        createElement(CardDetail, {
          card,
          anchor,
          canUse: true,
          onUse: noop,
          onClose: noop,
        }),
      );
      expect(html).toContain(`<h2`);
      expect(html).toContain(card.name);
      expect(html.match(/class="cost-orb /g)).toHaveLength(card.cost.length);
      for (const forbidden of [
        "使用済",
        "残マナ",
        "現在",
        "使用条件",
        "使用不可",
        "持ち越し",
        "HP",
      ])
        expect(html).not.toContain(forbidden);
      expect(html).toContain("使用する");
    },
  );

  it("使用可否はボタンにだけ反映し、固定効果本文は変化しない", () => {
    const card = CARDS.find((card) => card.id === "intercept")!;
    const view = (canUse: boolean, onUse: (() => void) | undefined) =>
      renderToStaticMarkup(
        createElement(CardDetail, {
          card,
          anchor,
          canUse,
          onUse,
          onClose: noop,
        }),
      );
    const available = view(true, noop),
      unavailable = view(false, noop),
      boss = view(false, undefined);
    const effect = (html: string) =>
      html.match(/class="card-detail-effect">(.*?)<\/p>/)?.[1];
    expect(effect(available)).toBe(effect(unavailable));
    expect(effect(boss)).toBe(effect(available));
    expect(effect(available)).toContain("累計8");
    expect(effect(available)).toContain("次の自ターン開始");
    expect(unavailable).toContain('disabled="">使用する</button>');
    expect(boss).not.toContain("使用する");
    expect(boss).toContain("閉じる");
  });

  it("増幅は動的な威力ではなく固定＋6と反撃対象外・期限を説明する", () => {
    const html = renderToStaticMarkup(
      createElement(CardDetail, {
        card: CARDS.find((c) => c.id === "amplify")!,
        anchor,
        canUse: true,
        onUse: noop,
        onClose: noop,
      }),
    );
    expect(html).toContain("反撃上限は強化しない");
    expect(html).toContain("＋6");
    expect(html).toContain("ターン終了時に失効");
    expect(html).toContain("任意マナ1個");
    expect(html).toContain("黄マナ1個");
  });
});

describe("UI-003 公開マナ袋の色玉", () => {
  it.each(["player", "boss"] as const)(
    "%sの実残量を赤→青→黄に並べ、ラベルを提供する",
    (side) => {
      const state = createBattle(8);
      state[side].bag = ["yellow", "blue", "red", "blue"];
      const html = renderToStaticMarkup(
        createElement(ManaPanel, { state, side }),
      );
      expect(html.match(/class="bag-orb \w+"/g)).toEqual([
        'class="bag-orb red"',
        'class="bag-orb blue"',
        'class="bag-orb blue"',
        'class="bag-orb yellow"',
      ]);
      expect(html).toContain('aria-label="赤マナ1個、青マナ2個、黄マナ1個"');
      expect(html).not.toContain(" ×");
      state[side].bag = [];
      const empty = renderToStaticMarkup(
        createElement(ManaPanel, { state, side }),
      );
      expect(empty).not.toContain('class="bag-orb ');
      expect(empty).toContain("赤マナ0個、青マナ0個、黄マナ0個");
    },
  );

  it("抽選と補充後の双方の袋に色玉の個数が追随する", () => {
    let state = createBattle(1);
    for (let turn = 0; turn < 5; turn++) {
      for (const side of ["player", "boss"] as const) {
        const html = renderToStaticMarkup(
          createElement(ManaPanel, { state, side }),
        );
        expect((html.match(/class="bag-orb /g) ?? []).length).toBe(
          state[side].bag.length,
        );
      }
      state = endTurn(state, []);
      if (state.phase === "drawing") state = finishDrawing(state);
      state = endTurn(state, []);
    }
  });
});
