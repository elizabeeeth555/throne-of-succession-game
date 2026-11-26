import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { expect, it, vi } from "vitest";
import { DeckExchange } from "./DeckExchange";
import { EffectDialog } from "./EffectDialog";
import { ManaPanel } from "./ManaPanel";
import { StyleDetail } from "./StyleDetail";
import { newRun, chooseStyle, previewStyle } from "../run";
import { createBattle } from "../battle/engine";
import { BUILDING_CARDS } from "../battle/buildingRules";
import { effectDescription } from "./CardDetail";
import { CardDetail } from "./CardDetail";
const noop = () => {};
it.each([
  ["slash", "5ダメージ"], ["heavy", "11ダメージ"], ["guard", "バリア4"],
  ["intercept", "バリア5"], ["ignite", "1ダメージ"],
  ["barrierRelease", "8＋使用直前"], ["barrierExtension", "バリア3"],
  ["deprive", "5ダメージ"], ["branch", "赤：8ダメージ／青：バリア7／黄：4ダメージ＋バリア3"],
  ["chainSlash", "いれば7ダメージ"], ["finisher", "枚数×4"],
  ["royalSlash", "18ダメージ"], ["shieldStrike", "3＋使用直前"],
  ["parry", "バリア3"], ["bombard", "本人に5ダメージ"], ["tricolor", "15ダメージ後"],
])("構築カード%sの詳細に再調整後の効果%sを表示する", (id, text) => {
  const card = BUILDING_CARDS.find((c) => c.id === id)!;
  const html = renderToStaticMarkup(createElement(CardDetail, {
    card, anchor: { isConnected: false, focus: noop }, canUse: false, onClose: noop,
  }));
  expect(html).toContain(text);
});
it("交換画面1は候補を先に表示し、デッキは詳細用、独立操作は獲得しないだけになる", () => {
  const run = chooseStyle(previewStyle(newRun(45, true), "護"), "護");
  const before = structuredClone(run);
  const onExchange = vi.fn(), onSkip = vi.fn();
  const html = renderToStaticMarkup(
    createElement(DeckExchange, { run, onExchange, onSkip }),
  );
  expect(html.match(/<article/g)).toHaveLength(8);
  expect(html).toContain("deck-exchange--reworked");
  expect(html).toContain("残り2回");
  expect(html.indexOf('class="exchange-offers"')).toBeLessThan(
    html.indexOf('class="exchange-deck"'),
  );
  expect(html).toContain('class="exchange-actions"><button>獲得しない</button>');
  expect(html).not.toContain("キャンセル");
  expect(html).not.toMatch(/<button[^>]*>確定<\/button>/);
  expect(html).not.toContain("入れ替える");
  expect(html.match(/aria-haspopup="dialog"/g)).toHaveLength(5);
  expect(html).not.toContain("exchange-offer-detail");
  expect(html).not.toContain("exchange-deck-detail");
  expect(html).not.toContain("所属");
  expect(html).not.toContain("流派属性");
  expect(onExchange).not.toHaveBeenCalled();
  expect(onSkip).not.toHaveBeenCalled();
  expect(run).toEqual(before);
});

it.each(BUILDING_CARDS)("$nameの獲得候補は本体で選択でき、全文の元データとコストを省略せず保持する", (card) => {
  const original = chooseStyle(previewStyle(newRun(45, true), "力"), "力");
  const run = {
    ...original,
    offered: [card.id],
    champion: {
      ...original.champion!,
      deck: BUILDING_CARDS.filter((c) => c.id !== card.id).slice(0, 5),
    },
  };
  const before = structuredClone(run);
  const onExchange = vi.fn(), onSkip = vi.fn();
  const html = renderToStaticMarkup(
    createElement(DeckExchange, { run, onExchange, onSkip }),
  );
  const offer = html.slice(html.indexOf('<article class="exchange-offer '), html.indexOf('<section class="exchange-deck"'));
  const effect = renderToStaticMarkup(createElement("span", null, effectDescription(card))).slice(6, -7);
  expect(offer).toContain(effect);
  expect(offer).toContain(`${card.name}を獲得候補に選ぶ`);
  expect(offer.match(/class="cost-orb /g)).toHaveLength(card.cost.length);
  expect(offer).not.toContain('aria-haspopup="dialog"');
  expect(offer).not.toContain("exchange-offer-detail");
  expect(onExchange).not.toHaveBeenCalled();
  expect(onSkip).not.toHaveBeenCalled();
  expect(run).toEqual(before);
});

it.each([0, 1, 2])("交換候補が%d枚なら全候補だけを表示し、見送りと5枚の閲覧を維持する", (count) => {
  const original = chooseStyle(previewStyle(newRun(45, true), "力"), "力");
  const run = { ...original, offered: original.offered!.slice(0, count) };
  const before = structuredClone(run);
  const html = renderToStaticMarkup(
    createElement(DeckExchange, { run, onExchange: noop, onSkip: noop }),
  );
  expect(html.match(/class="exchange-offer-select"/g) ?? []).toHaveLength(count);
  expect(html.match(/class="exchange-deck-card"/g)).toHaveLength(5);
  expect(html).toContain("獲得しない");
  expect(html.includes("獲得できる候補はありません。")).toBe(count === 0);
  expect(run).toEqual(before);
});

it("交換カードの名前枠には名前だけを表示し、コストは個別の色丸と灰色任意で分離する", () => {
  const run = chooseStyle(previewStyle(newRun(45, true), "護"), "護");
  const html = renderToStaticMarkup(
    createElement(DeckExchange, {
      run: { ...run, offered: ["amplify", "bombard", "royalSlash"] },
      onExchange: noop,
      onSkip: noop,
    }),
  );
  expect([...html.matchAll(/class="exchange-name">([^<]+)<\/span>/g)].map((m) => m[1])).toEqual([
    "増幅", "爆撃", "王断", ...run.champion!.deck.map((c) => c.name),
  ]);
  expect(html).toContain('class="cost-orb any" role="img" aria-label="任意マナ1個">任意');
  expect(html).not.toContain('class="cost-orb white"');
  const royal = html.slice(html.indexOf("exchange-offer red"), html.indexOf('class="exchange-deck"'));
  expect(royal.match(/aria-label="赤マナ1個"/g)).toHaveLength(3);
  for (const button of html.match(/<button\b[^>]*>[\s\S]*?<\/button>/g) ?? [])
    expect(button.match(/<button\b/g)).toHaveLength(1);
});
it("構築の初期護は現行5枚、力の増幅説明だけを1.5倍へ差し替える", () => {
  const view = (style: "護" | "力", building: boolean) =>
    renderToStaticMarkup(
      createElement(StyleDetail, {
        style,
        building,
        hero: "英雄",
        canConfirm: true,
        onConfirm: noop,
        onBack: noop,
      }),
    );
  expect(view("護", true)).not.toContain("護壁解放");
  expect(view("護", true)).toContain("結界展延");
  expect(view("護", true)).toContain("盾打");
  expect(view("護", true)).toContain("自分のバリアは消費しない");
  expect(view("護", false)).toContain("護壁解放");
  expect(view("護", false)).not.toContain("盾打");
  expect(view("力", true)).toContain("1.5倍");
  expect(view("力", false)).toContain("＋6");
});
it("再編は候補2個と通常色だけを提示し、閲覧で袋・乱数を変えない", () => {
  const deck = ["reorganize", "slash", "guard", "heavy", "parry"].map((id) =>
    BUILDING_CARDS.find((c) => c.id === id)!,
  );
  const state = createBattle(7, {
    player: {
      deck,
      initialBag: ["red", "blue", "yellow"],
      name: "英雄",
      building: true,
    },
  });
  state.player.mana = [{ id: 100, color: "yellow", old: false }];
  const before = structuredClone(state);
  const html = renderToStaticMarkup(
    createElement(EffectDialog, {
      state,
      index: 0,
      onCancel: noop,
      onConfirm: noop,
    }),
  );
  expect(html.match(/袋 #/g)).toHaveLength(2);
  expect(html).toContain("効果対象");
  expect(html).toContain("キャンセル");
  expect(html).toContain('disabled="">確定');
  expect(state).toEqual(before);
});
it("白の支払い色は未選択のままでは確定できず、袋の白・爆弾と補充構成を表示する", () => {
  const deck = ["heavy", "slash", "guard", "reorganize", "parry"].map((id) =>
    BUILDING_CARDS.find((c) => c.id === id)!,
  );
  const state = createBattle(7, {
    player: {
      deck,
      initialBag: ["red", "blue", "yellow"],
      name: "英雄",
      building: true,
    },
  });
  state.player.mana = [
    { id: 100, color: "white", old: true },
    { id: 101, color: "red", old: false },
  ];
  state.player.bag = ["white", "bomb", "blue"];
  const html = renderToStaticMarkup(
    createElement(EffectDialog, {
      state,
      index: 0,
      onCancel: noop,
      onConfirm: noop,
    }),
  );
  expect(html).toContain('aria-label="白 #100 の支払い色"');
  expect(html).toContain('disabled="">確定');
  const panel = renderToStaticMarkup(
    createElement(ManaPanel, { state, side: "player" }),
  );
  expect(panel).toContain("白マナ1個");
  expect(panel).toContain("爆弾マナ1個");
  expect(panel).toContain("補充構成");
  expect(panel).toContain("white");
  expect(panel).toContain("bomb");
  expect(panel).toContain("5ダメージ");
  expect(panel).toContain("同時2個まで");
});
