import { bossManaSlots } from "./battle";
import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import {
  CARDS,
  RULES,
  COLORS,
  createBattle,
  canPlay,
  validAmplifyPayment,
  play,
  convert,
  endTurn,
  bossStep,
  type Mana,
  type Side,
} from "./battle";
import "./style.css";
import "./mobile.css";
const names = { any: "任意", red: "赤", blue: "青", yellow: "黄" };
const cardDisplayOrder = ["slash", "heavy", "guard", "intercept", "amplify"];
// Change only the on-screen order: battle state and AI keep the original card indexes.
const displayedCards = CARDS.map((c, i) => ({ c, i })).sort(
  (a, b) =>
    cardDisplayOrder.indexOf(a.c.id) - cardDisplayOrder.indexOf(b.c.id),
);
function App() {
  const [s, set] = useState(() => createBattle());
  const [dialog, D] = useState<"save" | "convert" | "amplify" | null>(null);
  const [selected, S] = useState<number[]>([]);
  const [color, C] = useState(COLORS[0]);
  const active = s.turn === "player" && !s.result;
  useEffect(() => {
    if (s.turn === "boss" && !s.result) {
      const timer = setTimeout(
        () => set(bossStep(s)),
        s.phase === "drawing" ? 1100 : 750,
      );
      return () => clearTimeout(timer);
    }
  }, [s]);
  function orb(m: Mana, click?: () => void) {
    return (
      <button
        key={m.id}
        className={`orb ${m.color} ${selected.includes(m.id) ? "selected" : ""}`}
        onClick={click}
        disabled={!click}
        aria-label={`${names[m.color]}マナ${m.old ? "・持ち越し" : "・新規"} #${m.id}`}
        title={
          m.old ? "持ち越し：このターン終了で失効・再保存不可" : names[m.color]
        }
      >
        {m.old ? "↶" : ""}
      </button>
    );
  }
  function panel(side: Side) {
    const f = s[side];
    return (
      <section className={`panel ${side}`}>
        <div className="health">
          <small>
            {side === "boss" ? "THE KING / ボス" : "CHALLENGER / 自分"}
          </small>
          <h2>
            HP {f.hp}
            <span> / {RULES.hp}</span>
          </h2>
          <meter min="0" max={RULES.hp} value={f.hp} />
          <p>
            バリア {f.barrier} · 迎撃残量 {f.counter}{" "}
            {f.amp ? "· 増幅待機" : ""}
          </p>
        </div>
        <div className="deck">
          <small>固定手札 / 各ターン1回</small>
          <div className="cards">
            {displayedCards.map(({ c, i }) => (
              <button
                key={c.name}
                className={`card ${c.id} ${f.used.includes(i) ? "used" : ""}`}
                disabled={
                  side === "boss" || !active || !!dialog || !canPlay(s, i)
                }
                onClick={() => {
                  if (c.id === "amplify") {
                    D("amplify");
                    S([]);
                  } else set(play(s, i));
                }}
              >
                <b>{c.name}</b>
                <strong>{c.icon}</strong>
                <span>{c.cost.map((c) => names[c]).join("＋")}</span>
                <small>
                  {c.id === "amplify"
                    ? "次の効果 ×2"
                    : c.damage
                      ? `${c.damage} ダメージ`
                      : `バリア ${c.barrier}`}
                  {c.counter ? ` / 反撃 ${c.counter}` : ""}
                </small>
                {f.used.includes(i) && <em>使用済</em>}
              </button>
            ))}
          </div>
        </div>
        <div className="mana">
          <div>
            <small>
              {side === "boss" && s.turn === "player"
                ? "次回抽選予告（行動予告ではありません）"
                : "抽選済マナ / 使用可能"}
            </small>
            <div className="slots">
              {side === "boss"
                ? Array.from({ length: 3 }, (_, i) =>
                    bossManaSlots(s)[i] ? (
                      orb(bossManaSlots(s)[i]!)
                    ) : (
                      <span className="empty" key={i} />
                    ),
                  )
                : f.mana.filter((m) => !m.old).map((m) => orb(m))}
            </div>
          </div>
          <div className="reserves">
            <div>
              <small>マナ袋（残り）</small>
              <p>
                {COLORS.map((c) => (
                  <span key={c} className={`count ${c}`}>
                    {names[c]} ×{f.bag.filter((x) => x === c).length}{" "}
                  </span>
                ))}
              </p>
            </div>
            <div>
              <small>マナプール / 2枠</small>
              <div className="slots">
                {Array.from({ length: 2 }, (_, i) => {
                  const m = (
                    f.pool.length ? f.pool : f.mana.filter((m) => m.old)
                  )[i];
                  return m ? orb(m) : <span key={i} className="empty" />;
                })}
              </div>
            </div>
          </div>
          <small>マナ変換（無効） · 持ち越し ↶ は再保存不可</small>
        </div>
        {side === "player" && (
          <div className="actions">
            <button
              disabled={
                !RULES.conversionEnabled ||
                !active ||
                !!dialog ||
                !f.conversions ||
                !f.mana.length
              }
              onClick={() => {
                D("convert");
                S([]);
              }}
            >
              マナ変換（無効）
            </button>
            <button
              className="gold"
              disabled={!active || !!dialog}
              onClick={() => {
                D("save");
                S([]);
              }}
            >
              ターン終了
            </button>
          </div>
        )}
      </section>
    );
  }
  return (
    <main>
      <header>
        <b>♛ 継戦の王座</b>
        <span>MANA BATTLE / PoC 01</span>
        <span>
          第 {s.round} ターン ·{" "}
          {s.result
            ? "戦闘終了"
            : s.turn === "player"
              ? "あなたの行動"
              : s.phase === "drawing"
                ? "ボス：抽選完了 → 行動待機"
                : "ボスの行動"}
        </span>
      </header>
      {panel("boss")}
      <section className="arena">
        <div className="arch" />
        <div className="king" aria-label="王の仮立ち絵">
          <div className="crown">♛</div>
          <div className="face">♜</div>
          <div className="robe">王</div>
        </div>
        <div className="caption">
          <small>THE THRONE OF SUCCESSION</small>
          <h1>
            王を討て。
            <br />
            そして、王となれ。
          </h1>
          <p>公開された袋を読み、次の一手を残す。</p>
        </div>
        <details className="log">
          <summary>戦闘ログ</summary>
          {s.log.map((l, i) => (
            <div key={i}>{l}</div>
          ))}
        </details>
      </section>
      {panel("player")}
      <footer>
        カードを選んで即時使用。持ち越しマナを優先消費。保存は「ターン終了」から。増幅は次の数値効果を2倍
        / 迎撃は待機中の累計上限。
      </footer>
      {(dialog || s.result) && (
        <div className="overlay">
          <section
            className="modal"
            role="dialog"
            aria-modal="true"
            aria-label={
              s.result
                ? "戦闘結果"
                : dialog === "save"
                  ? "マナ保存"
                  : dialog === "amplify"
                    ? "増幅のマナ選択"
                    : "マナ変換"
            }
          >
            {s.result ? (
              <>
                <h2>
                  {s.result === "draw"
                    ? "引き分け"
                    : s.result === "player"
                      ? "勝利 — 王座はあなたに"
                      : "敗北 — 王は待っている"}
                </h2>
                <button
                  className="gold"
                  onClick={() => {
                    set(createBattle());
                    D(null);
                    S([]);
                  }}
                >
                  もう一度
                </button>
              </>
            ) : (
              <>
                <h2>
                  {dialog === "save"
                    ? "次のターンへ残すマナ"
                    : dialog === "amplify"
                      ? "増幅のマナ選択"
                      : "マナ変換"}
                </h2>
                <p>
                  {dialog === "save"
                    ? "新規マナを0〜2個選択。持ち越しは失効し、再保存できません。"
                    : dialog === "amplify"
                      ? "黄を含む2個を選択。↶ は持ち越し、印なしは新規。選んだマナだけを消費します。"
                      : "マナ1個と変更先の色を選んでください。"}
                </p>
                <div className="slots">
                  {s.player.mana
                    .filter((m) => dialog !== "save" || !m.old)
                    .map((m) =>
                      orb(m, () =>
                        S(
                          dialog === "convert"
                            ? [m.id]
                            : selected.includes(m.id)
                              ? selected.filter((id) => id !== m.id)
                              : selected.length < 2
                                ? [...selected, m.id]
                                : selected,
                        ),
                      ),
                    )}
                </div>
                {dialog === "convert" && (
                  <label>
                    変更先{" "}
                    <select
                      value={color}
                      onChange={(e) => C(e.target.value as typeof color)}
                    >
                      {COLORS.map((c) => (
                        <option key={c} value={c}>
                          {names[c]}
                        </option>
                      ))}
                    </select>
                  </label>
                )}
                <div className="actions">
                  <button
                    onClick={() => {
                      D(null);
                      S([]);
                    }}
                  >
                    {dialog === "amplify" ? "キャンセル" : "戻る"}
                  </button>
                  <button
                    className="gold"
                    disabled={
                      (dialog === "amplify" &&
                        !validAmplifyPayment(s, selected)) ||
                      (dialog === "convert" &&
                        (selected.length !== 1 ||
                          s.player.mana.find((m) => m.id === selected[0])
                            ?.color === color))
                    }
                    onClick={() => {
                      set(
                        dialog === "save"
                          ? endTurn(s, selected)
                          : dialog === "amplify"
                            ? play(
                                s,
                                CARDS.findIndex((c) => c.id === "amplify"),
                                selected,
                              )
                            : convert(s, selected[0], color),
                      );
                      D(null);
                      S([]);
                    }}
                  >
                    {dialog === "save"
                      ? `${selected.length}個保存して終了`
                      : dialog === "amplify"
                        ? "確定"
                        : "変換を確定"}
                  </button>
                </div>
              </>
            )}
          </section>
        </div>
      )}
    </main>
  );
}
createRoot(document.getElementById("root")!).render(<App />);
