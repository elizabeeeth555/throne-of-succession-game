import type { Card } from "./rules";
export type Color = "red" | "blue" | "yellow";
export type Side = "player" | "boss";
export interface Mana {
  id: number;
  color: Color;
  old: boolean;
  /** 旧M2ログの読み取り互換用。現在の効果・表示では使用しない。 */
  tuned?: boolean;
}
export interface Fighter {
  deck?: readonly Card[];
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
  bag: Color[];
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
  lastAction?: { paid: Mana[]; returned: Mana[]; drawn: Mana[]; destroyed: Mana[]; options: EffectChoice };
}

export interface EffectChoice { targetId?: number; color?: Color; returnId?: number }
