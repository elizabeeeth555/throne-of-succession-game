import { RULES } from "./rules";
import { canPlay, deckOf, endTurn, finishDrawing, play } from "./engine";
import { legalCardActions, type CardAction } from "./legalActions";
import type { Battle, Fighter, Color } from "./types";

// 現在の5枚・最大5マナの全構成を計測し、この範囲を十分に覆う暫定値とする。
// 経過時間ではなく仕事量で打ち切るため、同じ入力で結果が再現できる。
export const AI_SEARCH_LIMITS = { maxTransitions: 2048, maxDepth: 12 };
export interface SearchLimits {
  maxTransitions: number;
  maxDepth: number;
}
export interface SearchResult {
  action?: CardAction;
  score: number;
  transitions: number;
  states: number;
  merged: number;
  cutoff: boolean;
}

function fighterKey(f: Fighter) {
  const tokens = (mana: Fighter["mana"]) =>
    mana.map((m) => `${m.color}:${m.old}`).sort();
  // 現在のルールでは同色・同期限のIDだけが違うマナは交換可能。
  // 調律の対象も解決後は色と期限だけが影響する。IDを継続参照する効果には要見直し。
  return {
    ...f,
    mana: tokens(f.mana),
    pool: tokens(f.pool),
    used: [...f.used].sort((a, b) => a - b),
  };
}
function stateKey(s: Battle) {
  // ログ以外の戦闘情報を含め、効果・期限・使用履歴などを落とさない。
  return JSON.stringify({
    ...s,
    log: undefined,
    lastAction: undefined,
    player: fighterKey(s.player),
    boss: fighterKey(s.boss),
  });
}

function scoreState(initial: Battle, candidate: Battle): number {
  if (candidate.result === "boss") return Infinity;
  if (candidate.result === "player") return -Infinity;
  if (candidate.result === "draw") return 0;
  const opportunities = deckOf(candidate).filter((_, i) =>
    canPlay(candidate, i),
  ).length;
  // 未来の抽選や相手行動は予測せず、既知の残バリアの持越権だけを評価する。
  const carriedBefore = initial.boss.barrierCarry ? initial.boss.barrier : 0;
  const carriedAfter = candidate.boss.barrierCarry ? candidate.boss.barrier : 0;
  const hpDamage = initial.player.hp - candidate.player.hp;
  const barrierDamage = initial.player.barrier - candidate.player.barrier;
  // 展延中のバリアは次ターンの護壁解放につながるため、削る価値が高い。
  // ただし通常バリアを無条件に追撃せず、確定的な敗北は上の勝敗判定を優先する。
  const barrierPressure = initial.player.barrierCarry ? 8 : 3;
  const attackInitiative = hpDamage > 0 || barrierDamage > 0 ? 4 : 0;
  // 火力・バリア評価を中心に維持し、手応えのある攻撃を小さく後押しする。
  // 自傷・反撃によるHP損失と残る行動余地も評価する。
  return (
    hpDamage * 10 +
    (candidate.boss.hp - initial.boss.hp) * 10 +
    barrierDamage * barrierPressure +
    attackInitiative +
    (candidate.boss.barrier - initial.boss.barrier) *
      (initial.boss.hp <= RULES.hp / 2 ? 2 : 0.5) +
    (candidate.boss.counter - initial.boss.counter) * 0.25 +
    (carriedAfter - carriedBefore) * 0.5 +
    candidate.boss.mana.length * 0.1 +
    opportunities * 0.05 +
    (initial.player.pool.length - candidate.player.pool.length) * 2
  );
}

interface Frame {
  state: Battle;
  first?: CardAction;
  depth: number;
  actions: Generator<CardAction>;
}
export function searchBossAction(
  state: Battle,
  limits: SearchLimits = AI_SEARCH_LIMITS,
): SearchResult {
  const result: SearchResult = {
    score: scoreState(state, state),
    transitions: 0,
    states: 1,
    merged: 0,
    cutoff: false,
  };
  if (state.turn !== "boss" || state.result || state.phase !== "acting")
    return result;
  const budget = Number.isFinite(limits.maxTransitions)
    ? Math.max(1, Math.floor(limits.maxTransitions))
    : AI_SEARCH_LIMITS.maxTransitions;
  const depthLimit = Number.isFinite(limits.maxDepth)
    ? Math.max(1, Math.floor(limits.maxDepth))
    : AI_SEARCH_LIMITS.maxDepth;
  const seen = new Set([stateKey(state)]);
  const stack: Frame[] = [
    { state, depth: 0, actions: legalCardActions(state) },
  ];
  // 反復DFSでカード順序・支払い集合を一緒に辿る。勝利と通常評価に別の経路を作らない。
  while (stack.length) {
    const frame = stack[stack.length - 1];
    const next = frame.actions.next();
    if (next.done) {
      stack.pop();
      continue;
    }
    if (result.transitions >= budget) {
      result.cutoff = true;
      break;
    }
    const action = next.value;
    // 追加抽選の結果を探索で評価しない。実行まで非公開の乱数を見ない。
    const card = deckOf(frame.state)[action.cardIndex];
    const hiddenDraw =
      card.id === "tune" ||
      (card.id === "branch" &&
        action.manaIds.every(
          (id) =>
            frame.state.boss.mana.find((m) => m.id === id)?.color === "yellow",
        ));
    const simulation = hiddenDraw ? { ...frame.state, seed: 0 } : frame.state;
    const candidate = play(
      simulation,
      action.cardIndex,
      action.manaIds,
      action.options,
    );
    if (hiddenDraw && candidate !== simulation) {
      // 未公開トークンの色を評価にも後続の合法手判定にも利用しない。
      const unknownIds = candidate.lastAction!.drawn.map((m) => m.id);
      candidate.boss.mana = candidate.boss.mana.filter(
        (m) => !unknownIds.includes(m.id),
      );
      candidate.boss.drawn = candidate.boss.drawn.filter(
        (m) => !unknownIds.includes(m.id),
      );
      candidate.boss.bag = [...frame.state.boss.bag];
      candidate.seed = frame.state.seed;
      candidate.nextId = frame.state.nextId;
    }
    result.transitions++;
    if (candidate === simulation) continue;
    const first = frame.first ?? action;
    const score = scoreState(state, candidate);
    if (score > result.score) {
      result.score = score;
      result.action = first;
    }
    const key = stateKey(candidate);
    if (seen.has(key)) {
      result.merged++;
      continue;
    }
    seen.add(key);
    result.states++;
    // 追加抽選の色は未知のまま、既知の残マナ・変色結果だけで後続を探索する。
    // 実行後の次の判断では、実際に抽選されたマナも使用できる。
    if (candidate.result) continue;
    const depth = frame.depth + 1;
    if (depth >= depthLimit) {
      if (!legalCardActions(candidate).next().done) result.cutoff = true;
      continue;
    }
    stack.push({
      state: candidate,
      first,
      depth,
      actions: legalCardActions(candidate),
    });
  }
  return result;
}

export function bossStep(s: Battle): Battle {
  if (s.turn !== "boss" || s.result) return s;
  if (s.phase === "drawing") return finishDrawing(s);
  const { action } = searchBossAction(s);
  // 探索時に選んだ物理IDをそのまま共通エンジンへ渡す。再度の自動支払いはしない。
  if (action) return play(s, action.cardIndex, action.manaIds, action.options);
  const priority: Color[] =
    s.boss.hp <= RULES.hp / 2
      ? ["blue", "red", "yellow"]
      : ["red", "yellow", "blue"];
  const ids = s.boss.mana
    .filter((m) => !m.old)
    .sort((a, b) => priority.indexOf(a.color) - priority.indexOf(b.color))
    .slice(0, RULES.pool)
    .map((m) => m.id);
  return endTurn(s, ids);
}
