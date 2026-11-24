import { Children, createElement, isValidElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { StyleDetail } from "./StyleDetail";
import { ManaPanel } from "./ManaPanel";
import { createBattle } from "../battle";
import { STYLES, type Style } from "../battle/rules";
import { bagCounts } from "../run";

it.each(["player", "boss"] as const)(
  "%sの保存マナID=1と2枠目の空欄はReactキーが重複しない",
  (side) => {
    const state = createBattle(1);
    state[side].pool = [{ id: 1, color: "red", old: false }];
    function checkKeys(node: ReactNode): number {
      if (!isValidElement<{ className?: string; children?: ReactNode }>(node))
        return 0;
      const children = Children.toArray(node.props.children);
      if (node.props.className === "slots pool-slots") {
        const keys = children.filter(isValidElement).map((child) => child.key);
        expect(keys).toHaveLength(2);
        expect(new Set(keys).size).toBe(2);
        return 1;
      }
      return children.reduce<number>(
        (count, child) => count + checkKeys(child),
        0,
      );
    }
    expect(checkKeys(ManaPanel({ state, side }))).toBe(1);
  },
);

describe.each(Object.keys(STYLES) as Style[])("%sの詳細画面", (style) => {
  it("5枚、袋2択と正確な個数、確定・戻るを表示する", () => {
    const html = renderToStaticMarkup(
      createElement(StyleDetail, {
        style,
        hero: "アヴァン",
        canConfirm: true,
        onConfirm() {},
        onBack() {},
      }),
    );
    expect(html.match(/<article/g)).toHaveLength(5);
    expect(html.match(/type="radio"/g)).toHaveLength(2);
    expect(html.match(/<input[^>]*value="balanced"[^>]*>/)![0]).toContain(
      'checked=""',
    );
    expect(html).toContain("均等袋：赤3・青3・黄3");
    const c = bagCounts(style, "specialized");
    expect(html).toContain(
      `流派特化袋：赤${c.red}・青${c.blue}・黄${c.yellow}`,
    );
    expect(html).toContain(">確定</button>");
    expect(html).toContain(">戻る</button>");
  });
  it("使用済みなら確定ボタンを無効にする", () => {
    const html = renderToStaticMarkup(
      createElement(StyleDetail, {
        style,
        hero: "アヴァン",
        canConfirm: false,
        onConfirm() {},
        onBack() {},
      }),
    );
    expect(html).toContain('disabled="">確定</button>');
  });
});
it.each([0, 1, 2])("保存マナ%d個でも陣営別のプール表示は正確に2枠", (count) => {
  const b = createBattle(1);
  for (const side of ["player", "boss"] as const) {
    b[side].pool = Array.from({ length: count }, (_, i) => ({
      id: 100 + i,
      color: "red" as const,
      old: false,
    }));
    const html = renderToStaticMarkup(
      createElement(ManaPanel, { state: b, side }),
    );
    const pool = html.split('class="slots pool-slots"')[1].split("</div>")[0];
    expect(
      (pool.match(/<button/g) || []).length +
        (pool.match(/class="empty"/g) || []).length,
    ).toBe(2);
    expect(html).toContain('aria-label="マナプール（最大2個）"');
    expect(html).toContain("current-slots");
  }
});

it("技の説明と効果選択は新しい抽選・4/4を表示し、閲覧で戦闘を変更しない", async () => {
  const { styleDeck } = await import("../battle/rules");
  const { EffectDialog } = await import("./EffectDialog");
  const b = createBattle(1, {
    player: {
      name: "英雄",
      deck: styleDeck("技"),
      initialBag: ["red", "blue", "yellow"],
    },
  });
  b.player.mana = [
    { id: 100, color: "yellow", old: false },
    { id: 101, color: "blue", old: true, tuned: true },
  ];
  const before = structuredClone(b);
  const html = renderToStaticMarkup(
    createElement(StyleDetail, {
      style: "技",
      hero: "英雄",
      canConfirm: true,
      onConfirm() {},
      onBack() {},
    }),
  );
  expect(html).toContain("自分の袋からマナ1個を即時抽選");
  expect(html).toContain("黄：4ダメージ＋バリア4＋マナ1個抽選");
  expect(html).not.toContain("＋2");
  const dialog = renderToStaticMarkup(
    createElement(EffectDialog, {
      state: b,
      index: 2,
      onCancel() {},
      onConfirm() {},
    }),
  );
  expect(dialog).toContain("#101 持越");
  expect(dialog).toContain("効果対象");
  expect(dialog).toContain('aria-label="赤"');
  expect(dialog).toContain('aria-label="青"');
  expect(dialog).toContain('aria-label="黄"');
  expect(dialog).toContain('disabled="">確定</button>');
  expect(dialog).toContain("キャンセル");
  expect(dialog).not.toContain("＋2");
  expect(b).toEqual(before);
});
