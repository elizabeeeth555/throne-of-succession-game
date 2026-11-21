export function TopScreen({ canStart, onStart, onSettings, status }: {
  canStart: boolean; onStart: () => void; onSettings: () => void; status: string;
}) {
  return <main className="top-screen">
    <button className="top-settings" aria-label="データ収集設定" onClick={onSettings}>⚙ 設定</button>
    <h1>継戦の王座</h1>
    <p>マナ戦闘 PoC</p>
    <button disabled={!canStart} onClick={onStart}>プレイ開始</button>
    <p role="status">{status}</p>
  </main>;
}
