import { RULES } from "./rules";
import { canPlay, deckOf, endTurn, finishDrawing, play } from "./engine";
import { legalCardActions, type CardAction } from "./legalActions";
import type { Battle, Fighter, ManaColor } from "./types";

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

// 公開された補充構成と印字コストだけを見る。次回の抽選結果は使わない。
function refillUtility(f: Fighter) {
  const bag = f.refillBag ?? f.initialBag ?? [];
  return (f.deck ?? [])
    .flatMap((c) => c.cost)
    .filter((c) => c !== "any")
    .reduce(
      (value, color) =>
        value + Math.sqrt(bag.filter((c) => c === color).length),
      0,
    );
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
  const buildingBattle = initial.player.building || initial.boss.building;
  // 構築PoCではバリア削りを自分のHP損失（係数10）より重く評価し、
  // 非致死の反撃だけを理由に攻撃を控えない。確定敗北は上の勝敗判定で除外する。
  // 初代王にも適用するが、交換なし固定試遊の評価係数は維持する。
  const barrierPressure = buildingBattle ? 12 : initial.player.barrierCarry ? 8 : 3;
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
    (initial.player.pool.length - candidate.player.pool.length) * 2 +
    (initial.boss.building ? buildingScore(initial, candidate) : 0)
  );
}

function buildingScore(initial: Battle, candidate: Battle) {
  return (
    ((candidate.boss.amp ? 1 : 0) - (initial.boss.amp ? 1 : 0)) * 2 +
    ((candidate.boss.zanshinBonus ?? 0) - (initial.boss.zanshinBonus ?? 0)) *
      0.5 +
    (Number(!!candidate.boss.zanshinPending) -
      Number(!!initial.boss.zanshinPending)) *
      candidate.boss.counter *
      0.25 +
    (Number(!!candidate.boss.parryPending) -
      Number(!!initial.boss.parryPending)) *
      0.5 +
    (candidate.player.bag.filter((c) => c === "bomb").length -
      initial.player.bag.filter((c) => c === "bomb").length) *
      2 +
    (candidate.boss.bag.filter((c) => c === "white").length -
      initial.boss.bag.filter((c) => c === "white").length) +
    (initial.boss.bag.filter((c) => c === "bomb").length -
      candidate.boss.bag.filter((c) => c === "bomb").length) *
      2 +
    (refillUtility(candidate.boss) - refillUtility(initial.boss)) * 0.5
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
  // 実戦の乱数は探索に渡さない。確率効果は公開袋を使う代表結果で近似する。
  const publicState =
    state.player.building || state.boss.building
      ? structuredClone(state)
      : state;
  if (publicState !== state) {
    publicState.seed = 0;
    for (const side of ["player", "boss"] as const) {
      const f = publicState[side];
      const entries = f.bag
        .map((color, i) => ({ color, slot: f.bagSlots?.[i] ?? i }))
        .sort((a, b) => a.color.localeCompare(b.color));
      f.bag = entries.map((e) => e.color);
      f.bagSlots = entries.map((e) => e.slot);
    }
  }
  const seen = new Set([stateKey(publicState)]);
  const stack: Frame[] = [
    { state: publicState, depth: 0, actions: legalCardActions(publicState) },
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
            (frame.state.boss.mana.find((m) => m.id === id)?.color === "white"
              ? action.options?.whiteColors?.[id]
              : frame.state.boss.mana.find((m) => m.id === id)?.color) ===
            "yellow",
        ));
    const simulation = hiddenDraw
      ? {
          ...frame.state,
          seed: 0,
          boss: { ...frame.state.boss, bag: ["red" as const], bagSlots: [0] },
        }
      : frame.state;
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
      candidate.boss.bagSlots = frame.state.boss.bagSlots
        ? [...frame.state.boss.bagSlots]
        : undefined;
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
  if (
    result.action &&
    deckOf(state)[result.action.cardIndex].id === "reorganize"
  ) {
    // カードを選んだ後でのみ実際の提示候補を開示し、その中の合法な対象を選ぶ。
    const candidates = [...legalCardActions(state)].filter(
      (a) =>
        a.cardIndex === result.action!.cardIndex &&
        a.manaIds.join() === result.action!.manaIds.join(),
    );
    result.action = candidates.sort(
      (a, b) => reorganizationValue(state, b) - reorganizationValue(state, a),
    )[0];
  }
  return result;
}
function reorganizationValue(s: Battle, action: CardAction) {
  const next = play(s, action.cardIndex, action.manaIds, action.options);
  if (next === s) return -Infinity;
  return (
    refillUtility(next.boss) -
    next.boss.bag.filter((c) => c === "bomb").length * 2 +
    next.boss.bag.filter((c) => c === "white").length
  );
}

export function bossStep(s: Battle): Battle {
  if (s.turn !== "boss" || s.result) return s;
  if (s.phase === "drawing") return finishDrawing(s);
  const { action } = searchBossAction(s);
  if (action) {
    // 実戦状態での合法性は共通エンジンに再検証させ、支払いID・対象をそのまま適用する。
    const next = play(s, action.cardIndex, action.manaIds, action.options);
    if (next !== s) return next;
    // 候補の不一致等で拒否されても同じ操作を繰り返さず、通常の保存・終了へ進む。
  }
  const priority: ManaColor[] =
    s.boss.hp <= RULES.hp / 2
      ? ["white", "blue", "red", "yellow", "bomb"]
      : ["white", "red", "yellow", "blue", "bomb"];
  const ids = s.boss.mana
    .filter((m) => !m.old)
    .sort((a, b) => priority.indexOf(a.color) - priority.indexOf(b.color))
    .slice(0, RULES.pool)
    .map((m) => m.id);
  return endTurn(s, ids);
}
