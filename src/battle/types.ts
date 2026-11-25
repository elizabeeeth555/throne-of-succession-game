import type { Card } from "./rules";
export type Color = "red" | "blue" | "yellow";
export type ManaColor = Color | "white" | "bomb";
export type Side = "player" | "boss";
export interface Mana {
  id: number;
  color: ManaColor;
  slot?: number;
  old: boolean;
  /** 旧M2ログの読み取り互換用。現在の効果・表示では使用しない。 */
  tuned?: boolean;
}
export interface Fighter {
  deck?: readonly Card[];
  building?: boolean;
  refillBag?: Color[];
  bagSlots?: number[];
  directHit?: boolean;
  ampMultiplier?: number;
  ampTurns?: number;
  zanshinPending?: boolean;
  zanshinBonus?: number;
  parryPending?: boolean;
  parryTriggered?: boolean;
  bonusDrawCount?: number;
  initialBag?: Color[];
  name?: string;
  ignition?: boolean;
  hp: number;
  barrier: number;
  /** 次の自ターン開始時だけ残バリアを維持する権利。迎撃待機は延長しない。 */
  barrierCarry?: boolean;
  counter: number;
  /** 発動済みの反撃待機の属性。省略された従来状態は通常反撃として扱う。 */
  counterIgnoresBarrier?: boolean;
  amp: boolean;
  bag: ManaColor[];
  mana: Mana[];
  pool: Mana[];
  used: number[];
  conversions: number;
  drawn: Mana[];
}
export interface Battle {
  player: Fighter;
  boss: Fighter;
  turn: Side;
  round: number;
  phase: "acting" | "drawing";
  result: Side | "draw" | null;
  log: string[];
  seed: number;
  nextId: number;
  drawEffects?: Explosion[];
  lastAction?: {
    paid: Mana[];
    returned: Mana[];
    drawn: Mana[];
    destroyed: Mana[];
    options: EffectChoice;
    bagChanges?: BagChange[];
    offeredBag?: { id: number; color: ManaColor }[];
    bombs?: Explosion[];
  };
}

export interface EffectChoice {
  targetId?: number;
  color?: Color;
  returnId?: number;
  whiteColors?: Record<number, Color>;
}
export interface BagChange {
  side: Side;
  slot: number;
  before: ManaColor;
  after: ManaColor;
  permanent: boolean;
}
export interface Explosion {
  side: Side;
  token: Mana;
  absorbed: number;
  hpDamage: number;
}
