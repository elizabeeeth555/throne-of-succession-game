import type { Battle, Fighter } from "./types";

// 通常攻撃と爆発が同じバリア軽減・勝敗判定を使う。反撃等の起動は呼び出し側で区別する。
export function damage(f: Fighter, amount: number) {
  const absorbed = Math.min(f.barrier, amount);
  f.barrier -= absorbed;
  f.hp = Math.max(0, f.hp - (amount - absorbed));
  return absorbed;
}
export function checkResult(s: Battle) {
  if (!s.player.hp && !s.boss.hp) s.result = "draw";
  else if (!s.player.hp) s.result = "boss";
  else if (!s.boss.hp) s.result = "player";
}
