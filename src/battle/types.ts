export type Color = "red" | "blue" | "yellow";
export type Side = "player" | "boss";
export interface Mana {
  id: number;
  color: Color;
  old: boolean;
}
export interface Fighter {
  hp: number;
  barrier: number;
  counter: number;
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
}
