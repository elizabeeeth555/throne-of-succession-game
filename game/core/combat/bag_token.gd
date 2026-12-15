class_name BagToken
extends RefCounted
## 袋の中の個体1個を表す整数（トークン）。袋の中身・補充用構成は、この整数の並びで持つ。
## 強化のない通常のマナは ManaColor の値そのもの（0〜2）なので、色だけの袋の並びと同じに読める。
##
## 構成（下位から）：面（3ビット）・強化（2ビット）・元の色（2ビット）・強い爆弾（1ビット）。
## ・面：赤・青・黄（ManaColor）、白（ManaColor.WHITE）、爆弾（BOMB）。
## ・強化：ManaEnhancement。白と爆弾も、置き換える前のマナの強化を覚えておく（置換は一時で、個体は同じ）。
## ・元の色：白・爆弾が置き換える前の通常色（補充用構成の対応個体を探すのに使う）。通常のマナでは0。
## ・強い爆弾：爆撃＋で作った爆弾（爆発ダメージが大きい）。

## 爆弾の爆発の基礎ダメージ（通常・爆撃＋）。
const BOMB_DAMAGE: int = 5
const STRONG_BOMB_DAMAGE: int = 8
## 1つの袋が同時に保有できる爆弾の上限（現袋と予約袋の合計）。
const MAX_BOMBS: int = 2

## 爆弾の面。マナの色（ManaColor）の外にあり、実マナにはならない（抽選時に枠を消費して爆発する）。
const BOMB: int = ManaColor.BOMB

const _FACE_MASK: int = 0b111
const _ENHANCEMENT_SHIFT: int = 3
const _ORIGIN_SHIFT: int = 5
const _STRONG_BIT: int = 1 << 7


## 通常のマナのトークン。
static func normal(color: int, enhancement: int = ManaEnhancement.NONE) -> int:
	return color | (enhancement << _ENHANCEMENT_SHIFT)


static func face(token: int) -> int:
	return token & _FACE_MASK


static func enhancement(token: int) -> int:
	return (token >> _ENHANCEMENT_SHIFT) & 0b11


## 白・爆弾が置き換える前の通常色。通常のマナではその色。
static func origin_color(token: int) -> int:
	return face(token) if is_normal(token) else (token >> _ORIGIN_SHIFT) & 0b11


## 赤・青・黄のどれかの通常のマナか。
static func is_normal(token: int) -> bool:
	return face(token) <= ManaColor.YELLOW


static func is_white(token: int) -> bool:
	return face(token) == ManaColor.WHITE


static func is_bomb(token: int) -> bool:
	return face(token) == BOMB


static func is_strong_bomb(token: int) -> bool:
	return is_bomb(token) and (token & _STRONG_BIT) != 0


## 置き換える前の通常のマナ（色・強化）。通常のマナならそのもの。
static func base(token: int) -> int:
	return normal(origin_color(token), enhancement(token))


## 通常のマナを白に置き換える（強化は保つ）。
static func whitened(token: int) -> int:
	return ManaColor.WHITE | (enhancement(token) << _ENHANCEMENT_SHIFT) | (origin_color(token) << _ORIGIN_SHIFT)


## マナ（通常・白）を爆弾に置き換える（強化・元の色は保つ）。
static func bombed(token: int, strong: bool) -> int:
	return BOMB | (enhancement(token) << _ENHANCEMENT_SHIFT) | (origin_color(token) << _ORIGIN_SHIFT) | (_STRONG_BIT if strong else 0)


## 色だけを変える（強化は保つ）。白・爆弾は通常のマナに戻る。
static func recolored(token: int, color: int) -> int:
	return normal(color, enhancement(token))
