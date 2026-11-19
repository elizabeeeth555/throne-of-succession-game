import { LogStorage } from "./storage";
export const browserLogs = new LogStorage(() => window.localStorage);
declare const __BUILD_ID__: string;
export const buildId = __BUILD_ID__;
let sessionId: string | undefined;
export function tabSession(notify: (message: string) => void): string {
  if (sessionId) return sessionId;
  const id = crypto.randomUUID();
  try {
    // sessionStorageはopenerから複製され得るため、タブの名前空間を分ける。
    // window.nameは同じタブの再読込で維持され、新しい無名タブでは空になる。
    const prefix = "throne-telemetry:";
    if (!window.name.startsWith(prefix))
      window.name = prefix + crypto.randomUUID();
    const key = "throne.telemetry.session." + window.name;
    sessionId = sessionStorage.getItem(key) ?? id;
    sessionStorage.setItem(key, sessionId);
  } catch {
    sessionId = id;
    notify("セッション保存不可。再読込時のセッション継続はできません。");
  }
  return sessionId;
}
export function downloadLogs(notify: (message: string) => void) {
  try {
    const bundle = browserLogs.exportBundle();
    if (
      bundle.errors.length ||
      bundle.corrupt_records.length ||
      bundle.battles.some((b) => b.errors.length || b.unsaved)
    )
      notify(
        "破損・欠損・未保存を含むログを出力します。JSON内のerrorsを確認してください。",
      );
    const blob = new Blob([JSON.stringify(bundle, null, 2)], {
      type: "application/json",
    });
    const url = URL.createObjectURL(blob),
      link = document.createElement("a");
    try {
      link.href = url;
      link.download = "throne-telemetry.json";
      document.body.append(link);
      link.click();
    } finally {
      link.remove();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
    }
  } catch {
    notify("JSON出力に失敗しました。保存済みログは削除していません。");
  }
}
