export function TopScreen({ canStart, onStart, onSettings, status }: {
  canStart: boolean; onStart: () => void; onSettings: () => void; status: string;
}) {
  return <main className="top-screen">
    <h1>継戦の王座</h1>
    <p>マナ戦闘 PoC</p>
    <button disabled={!canStart} onClick={onStart}>プレイ開始</button>
    <button onClick={onSettings}>データ収集設定</button>
    <p role="status">{status}</p>
  </main>;
}
