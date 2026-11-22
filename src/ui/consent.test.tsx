import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";
import { TopScreen } from "./TopScreen";
import { ConsentModal } from "./ConsentModal";

const battleMount = vi.hoisted(() => vi.fn());
vi.mock("../app/BattleScreen", () => ({ BattleScreen: () => { battleMount(); return null; } }));
import { App } from "../app/App";

it("トップ表示ではBattleScreenを生成せず、プレイ開始ボタンは1つ", () => {
  const html = renderToStaticMarkup(createElement(App));
  expect(battleMount).not.toHaveBeenCalled();
  expect(html.match(/プレイ開始/g)).toHaveLength(1);
  expect(html).not.toContain("計測（開発者用）");
});
describe("TEL-002 同意表示", () => {
  it.each([false, true])("回答状態に応じてプレイ開始を有効にする %s", canStart => {
    const html = renderToStaticMarkup(createElement(TopScreen, { canStart, onStart() {}, onSettings() {}, status: "送信OFF" }));
    expect(html.includes('disabled=""')).toBe(!canStart);
    expect(html.match(/プレイ開始/g)).toHaveLength(1);
    expect(html).toContain('aria-label="データ収集設定"');
    expect(html).toContain('class="top-settings"');
    expect(html.match(/<button/g)).toHaveLength(2);
  });
  it("初回モーダルに必要な説明と明示2択を表示し、閉じるボタンを設けない", () => {
    const html = renderToStaticMarkup(createElement(ConsentModal, {
      initial: true, state: { answered: false, enabled: false, pending: false, busy: false, message: "送信OFF", error: null },
      onChange() {}, onDecline() {}, onClose() {},
    }));
    for (const text of ["収集に協力する", "送信しない", "90日", "サーバー初回受信", "JSON", "非同意", "匿名認証情報", "いつでも変更できます"])
      expect(html).toContain(text);
    expect(html).toContain("データ収集への協力");
    expect(html).not.toContain(">閉じる<");
  });
  it("同意・設定の失敗時は説明を隠し、エラー本文だけのポップアップを表示", () => {
    const error = "この環境にSupabase接続設定がありません。同意は成立していません。送信OFF。";
    const html = renderToStaticMarkup(createElement(ConsentModal, {
      initial: false, state: {
        answered: true, enabled: false, pending: false, busy: false,
        message: error, error,
      },
      onChange() {}, onDecline() {}, onClose() {},
    }));
    expect(html).toContain("consent-error-dialog");
    expect(html).toContain('role="alert"');
    expect(html).toContain(error);
    expect(html).toContain(">閉じる</button>");
    expect(html).not.toContain("カード使用・マナ操作");
    expect(html).not.toContain("収集に協力する");
  });

});
