import { useEffect, useRef, useState } from "react";
import type { CollectionState } from "../telemetry/remote/collector";

export function ConsentModal({ initial, state, onChange, onDecline, onClose }: {
  initial: boolean; state: CollectionState;
  onChange: (enabled: boolean, remove: boolean) => void;
  onDecline: () => void; onClose: () => void;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  const errorCloseRef = useRef<HTMLButtonElement>(null);
  const [dismissedError, setDismissedError] = useState<string | null>(null);
  const activeError = state.error && state.error !== dismissedError ? state.error : null;
  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    return () => dialog?.close();
  }, []);
  useEffect(() => {
    if (activeError) errorCloseRef.current?.focus();
  }, [activeError]);
  const change = (enabled: boolean, removeExisting: boolean) => {
    setDismissedError(null);
    onChange(enabled, removeExisting);
  };
  const remove = (enabled: boolean) => {
    if (window.confirm("本人の過去のサーバーログをすべて削除しますか？端末内ログは残ります。"))
      change(enabled, true);
  };
  return <dialog className={`consent-modal${activeError ? " consent-error-dialog" : ""}`}
    ref={ref} aria-labelledby={activeError ? undefined : "consent-title"} aria-label={activeError ? "エラー" : undefined}
    onCancel={e => {
      e.preventDefault();
      if (activeError) setDismissedError(activeError);
      else if (!initial && !state.busy) onClose();
    }}>
    {activeError ? <div className="consent-error-content">
      <p role="alert">{activeError}</p>
      <button ref={errorCloseRef} onClick={() => setDismissedError(activeError)}>閉じる</button>
    </div> : <>
    <h2 id="consent-title">{initial ? "データ収集への協力" : "データ収集設定"}</h2>
    <p>カード使用・マナ操作・戦闘結果・ルール／ビルド識別子を、バランス検証のために収集します。</p>
    <p>戦闘ログはサーバー初回受信から90日間保存し、日次削除します。収集は停止でき、過去のサーバーログも削除できます。認証情報・バックアップ等は別管理です。</p>
    <p>送信しなくても通常プレイできます。端末内のログは非同意でも保存され、JSON出力できます。匿名認証情報を失うと過去のサーバーログを削除できなくなる場合があります。</p>
    {initial && <p>※データ収集の設定は、トップ画面右上の「設定」からいつでも変更できます。</p>}
    <p role="status">{state.pending ? "処理待ち：送信OFF。再接続後に停止・削除を先に処理します。" : state.error ? "送信OFF" : state.message}</p>
    <div className="consent-actions">
      <button disabled={state.busy || state.pending} onClick={() => change(true, false)}>収集に協力する</button>
      {initial ? <button disabled={state.busy} onClick={onDecline}>送信しない</button> : <>
        <button disabled={state.busy} onClick={() => change(false, false)}>収集停止（過去ログ保持）</button>
        <button disabled={state.busy} onClick={() => remove(state.enabled)}>サーバーログ削除（同意維持可）</button>
        <button disabled={state.busy} onClick={() => remove(false)}>停止＋サーバーログ削除</button>
        <button disabled={state.busy} onClick={onClose}>閉じる</button>
      </>}
    </div>
    </>}
  </dialog>;
}
