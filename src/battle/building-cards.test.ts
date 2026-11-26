import { describe, expect, it } from "vitest";
import { BUILDING_CARDS, buildingDeck } from "./buildingRules";
import {
  canPlay,
  createBattle,
  deckOf,
  endTurn,
  finishDrawing,
  play,
} from "./engine";
import {
  changeBag,
  draw,
  explode,
  reorganizationPreview,
  validPayment,
} from "./mana";
import type { Battle, Color, EffectChoice, ManaColor, Side } from "./types";
const index = (s: Battle, id: string) => {
  const i = deckOf(s).findIndex((c) => c.id === id);
  if (i < 0) throw Error(`missing ${id}`);
  return i;
};
const foe = (side: Side): Side => (side === "player" ? "boss" : "player");
const pass = (s: Battle) => finishDrawing(endTurn(s, []));
function setup(side: Side, ids: string[]) {
  const selected = [
    ...new Set([...ids, "slash", "guard", "heavy", "ignite", "amplify"]),
  ]
    .slice(0, 5)
    .map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
  const normal = {
    deck: buildingDeck("力"),
    initialBag: [
      "red",
      "red",
      "red",
      "blue",
      "blue",
      "blue",
      "yellow",
      "yellow",
      "yellow",
    ] as Color[],
    name: "英雄",
    building: true,
  };
  let s = createBattle(7, {
    player: { ...normal, deck: side === "player" ? selected : normal.deck },
    boss: { ...normal, deck: side === "boss" ? selected : normal.deck },
  });
  if (side === "boss") s = pass(s);
  return s;
}
function mana(s: Battle, colors: ManaColor[]) {
  s[s.turn].mana = colors.map((color, i) => ({
    id: 100 + i,
    color,
    old: false,
  }));
  return s;
}
const use = (s: Battle, id: string, ids?: number[], options?: EffectChoice) =>
  play(s, index(s, id), ids, options);

describe.each(["player", "boss"] as Side[])("%sの追加カード", (side) => {
  it("連刃は別カードの有効な直接攻撃だけで4→7になり、次ターンで履歴をリセットする", () => {
    let s = mana(setup(side, ["chainSlash", "slash", "guard"]), ["red", "red"]);
    expect(use(s, "chainSlash")[foe(side)].hp).toBe(36);
    s[foe(side)].barrier = 20;
    s = use(s, "slash");
    s = use(s, "chainSlash");
    expect(s[foe(side)].barrier).toBe(8);
    s = pass(pass(s));
    expect(s[side].directHit).toBe(false);
  });
  it("終撃は先に使った防御・補助も数え、王断は赤3で18", () => {
    let s = mana(setup(side, ["finisher", "royalSlash", "guard", "ignite"]), [
      "blue",
      "yellow",
      "red",
      "red",
      "red",
    ]);
    s = use(use(s, "guard"), "ignite");
    s = use(s, "finisher", [102, 103], { returnId: 102 });
    expect(s[foe(side)].hp).toBe(27); // 点火1 + 終撃12
    const royal = mana(setup(side, ["royalSlash"]), ["red", "red", "red"]);
    expect(use(royal, "royalSlash")[foe(side)].hp).toBe(22);
    expect(
      canPlay(
        mana(setup(side, ["royalSlash"]), ["red", "red"]),
        index(royal, "royalSlash"),
      ),
    ).toBe(false);
  });
  it("構築増幅は非攻撃・0ダメージで消費せず、次自ターンまで残り正の基礎値だけを1.5倍にする", () => {
    let s = mana(setup(side, ["amplify", "shieldStrike", "guard", "heavy"]), [
      "yellow",
      "yellow",
      "red",
      "blue",
    ]);
    s = use(s, "amplify", [100, 101]);
    expect(canPlay(s, index(s, "amplify"))).toBe(false);
    expect(s[foe(side)].hp).toBe(40);
    expect(s[side].amp).toBe(true);
    s = use(s, "guard");
    expect(s[side]).toMatchObject({ barrier: 4, amp: true });
    s = pass(pass(s));
    expect(s[side]).toMatchObject({ amp: true, ampTurns: 1 });
    s = use(mana(s, ["red", "red"]), "heavy");
    expect(s[foe(side)].hp).toBe(24);
    expect(s[side].amp).toBe(false);
    let expired = use(
      mana(setup(side, ["amplify"]), ["yellow", "yellow"]),
      "amplify",
      [100, 101],
    );
    expired = pass(pass(expired));
    expired = pass(expired);
    expect(expired[side].amp).toBe(false);
  });
  it("盾打は半分・切捨て・上限10を確定後にバリアを最大2だけ消費する", () => {
    for (const barrier of [0, 1, 2, 7, 100]) {
      const s = mana(setup(side, ["shieldStrike"]), ["red"]);
      s[side].barrier = barrier;
      const n = use(s, "shieldStrike");
      expect(n[side].barrier).toBe(Math.max(0, barrier - 2));
      expect(n[foe(side)].hp).toBe(40 - Math.min(10, 3 + Math.floor(barrier / 2)));
    }
  });
  it("残心は敵ターン終了時の反撃残量を採り、増幅後に足して1回だけ消費する", () => {
    let s = mana(
      setup(side, ["intercept", "zanshin", "amplify", "heavy", "guard"]),
      ["blue", "blue", "blue"],
    );
    expect(use(s, "zanshin")).toBe(s);
    s = use(use(s, "intercept"), "zanshin");
    s = use(mana(pass(s), ["red"]), "slash");
    expect(s[side].counter).toBe(3);
    s = pass(s);
    expect(s[side]).toMatchObject({ counter: 0, zanshinBonus: 3 });
    s = use(mana(s, ["yellow", "yellow", "red", "red"]), "amplify", [100, 101]);
    s = use(s, "heavy");
    expect(s[foe(side)].hp).toBe(16); // 反撃5、その後floor(11×1.5)+3
    expect(s[side]).toMatchObject({ amp: false, zanshinBonus: 0 });
  });
  it("残心は敵が攻撃しなければ8を持ち越し、非攻撃では消費せず未使用ならターン終了で失効", () => {
    let s = mana(setup(side, ["intercept", "zanshin", "guard"]), [
      "blue",
      "blue",
      "blue",
    ]);
    s = use(use(s, "intercept"), "zanshin");
    s = pass(pass(s));
    expect(s[side].zanshinBonus).toBe(8);
    s = use(mana(s, ["blue"]), "guard");
    expect(s[side].zanshinBonus).toBe(8);
    expect(pass(s)[side].zanshinBonus).toBe(0);
  });
  it("受け流しは相手カードの吸収で1回だけ成立し、通常3枠の後に1個追加抽選する", () => {
    let s = mana(setup(side, ["parry", "guard"]), ["blue", "blue"]);
    s = use(use(s, "parry"), "guard");
    s = mana(pass(s), ["red", "red", "red"]);
    s = use(use(s, "slash"), "heavy");
    expect(s[side].parryTriggered).toBe(true);
    s = pass(s);
    expect(s[side].drawn).toHaveLength(4);
    expect(s[side]).toMatchObject({
      parryPending: false,
      parryTriggered: false,
    });
    expect(s[side].mana.filter((m) => !m.old)).toHaveLength(4);
  });
  it("爆発・反撃は受け流しを起動せず、条件未達なら追加抽選しない", () => {
    let s = use(mana(setup(side, ["parry"]), ["blue"]), "parry");
    explode(s, side, { id: 999, color: "bomb", old: false });
    expect(s[side].parryTriggered).toBe(false);
    s = pass(pass(s));
    expect(s[side].drawn).toHaveLength(3);
  });
  it("三原色は印字コストの赤青黄1を別カードで満たし、15ダメージと一時的な白置換を行う", () => {
    let s = mana(
      setup(side, ["slash", "guard", "ignite", "tricolor", "parry"]),
      ["red", "white", "yellow", "yellow"],
    );
    expect(use(s, "tricolor")).toBe(s);
    s = use(s, "slash", [100]);
    s = use(s, "guard", [101], { whiteColors: { 101: "blue" } });
    s = use(s, "ignite", [102]);
    const before = [...s[side].refillBag!],
      length = s[side].bag.length;
    s = use(s, "tricolor", [103]);
    expect(s[foe(side)].hp).toBe(19);
    expect(s[side].bag).toHaveLength(length);
    expect(s[side].bag.filter((c) => c === "white")).toHaveLength(1);
    expect(s[side].refillBag).toEqual(before);
  });
  it("三原色は通常色が袋になければ白を増やさず、ダメージだけ解決する", () => {
    const s = mana(setup(side, ["slash", "guard", "ignite", "tricolor"]), [
      "yellow",
    ]);
    s[side].used = [index(s, "slash"), index(s, "guard"), index(s, "ignite")];
    s[side].bag = ["white", "bomb"];
    s[side].bagSlots = [0, 1];
    const n = use(s, "tricolor");
    expect(n[foe(side)].hp).toBe(25);
    expect(n[side].bag).toEqual(["white", "bomb"]);
  });
});

it.each(["bomb", "white", "red"] as ManaColor[])(
  "再編は実トークン%sを提示し、選んだ1個だけ現在袋と補充構成へ永続反映する",
  (color) => {
    const s = mana(setup("player", ["reorganize"]), ["yellow"]);
    s.player.bag = [color, "blue"];
    s.player.bagSlots = [0, 4];
    const before = structuredClone(s),
      preview = reorganizationPreview(s);
    expect(reorganizationPreview(s)).toEqual(preview);
    expect(s).toEqual(before);
    expect(new Set(preview.candidates.map((c) => c.id)).size).toBe(2);
    expect(use(s, "reorganize", [100], { targetId: 999, color: "blue" })).toBe(
      s,
    );
    const n = use(s, "reorganize", [100], { targetId: 0, color: "yellow" });
    expect(n.player.bag).toEqual(["yellow", "blue"]);
    expect(n.player.refillBag![0]).toBe("yellow");
    expect(n.player.refillBag!.slice(1)).toEqual(
      before.player.refillBag!.slice(1),
    );
    expect(n.player.initialBag).toEqual(before.player.initialBag);
    expect(n.lastAction!.offeredBag).toEqual(preview.candidates);
    draw(n, "player", 2);
    const refilled = draw(n, "player", 9);
    expect(refilled.map((m) => m.color).sort()).toEqual(
      [...n.player.refillBag!].sort(),
    );
  },
);
it("空袋の再編は選択確定後だけ補充・乱数を進め、同じ色への変更を拒否する", () => {
  const s = mana(setup("player", ["reorganize"]), ["yellow"]);
  s.player.bag = [];
  s.player.bagSlots = [];
  const before = structuredClone(s),
    p = reorganizationPreview(s);
  expect(s).toEqual(before);
  const target = p.candidates[0];
  expect(
    use(s, "reorganize", [100], {
      targetId: target.id,
      color: target.color as Color,
    }),
  ).toBe(s);
  const color = target.color === "red" ? "blue" : "red";
  const n = use(s, "reorganize", [100], { targetId: target.id, color });
  expect(n.player.bag).toHaveLength(9);
  expect(n.seed).toBe(p.state.seed);
});
it("爆撃は1個を一時置換し、空袋・袋と予告の合計上限2を拒否する", () => {
  const s = mana(setup("player", ["bombard"]), ["yellow", "red"]);
  s.boss.bag = ["blue"];
  s.boss.bagSlots = [3];
  const before = structuredClone(s),
    n = use(s, "bombard");
  expect(n.boss.bag).toEqual(["bomb"]);
  expect(n.boss.refillBag).toEqual(before.boss.refillBag);
  expect(s).toEqual(before);
  expect(n.lastAction!.bagChanges![0]).toMatchObject({
    before: "blue",
    after: "bomb",
    permanent: false,
  });
  const pending = structuredClone(s);
  pending.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  pending.boss.bag = ["bomb", "blue"];
  pending.boss.bagSlots = [0, 3];
  expect(use(pending, "bombard")).toBe(pending);
  s.boss.bag = [];
  expect(use(s, "bombard")).toBe(s);
});
it("白は1個分だけを満たし、不正指定・重複・不足色を拒否して元の白色を保持する", () => {
  const s = mana(setup("player", ["royalSlash", "ignite"]), [
    "white",
    "red",
    "red",
  ]);
  expect(
    validPayment(s.player.mana, ["red", "red"], [100], { 100: "red" }),
  ).toBe(false);
  expect(use(s, "royalSlash", [100, 101, 102])).toBe(s);
  expect(
    use(s, "royalSlash", [100, 100, 102], { whiteColors: { 100: "red" } }),
  ).toBe(s);
  expect(
    use(s, "royalSlash", [100, 101, 102], { whiteColors: { 100: "blue" } }),
  ).toBe(s);
  s.player.ignition = true;
  s.player.mana[0].old = true;
  const n = use(s, "royalSlash", [100, 101, 102], {
    whiteColors: { 100: "red" },
    returnId: 100,
  });
  expect(n.player.mana).toEqual([{ id: 100, color: "white", old: true }]);
  expect(endTurn(n, [100])).toBe(n);
  expect(n.lastAction!.paid[0].color).toBe("white");
  expect(n.log).toContain("白 #100 を red として支払い");
});
it.each(["red", "blue", "yellow"] as Color[])(
  "分岐術の白任意枠を%sで確定して分岐する",
  (color) => {
    const s = mana(setup("player", ["branch"]), ["yellow", "white"]);
    const n = use(s, "branch", [100, 101], { whiteColors: { 101: color } });
    expect(n[foe(s.turn)].hp).toBe(
      color === "red" ? 32 : color === "yellow" ? 36 : 40,
    );
    expect(n.player.barrier).toBe(
      color === "blue" ? 7 : color === "yellow" ? 3 : 0,
    );
    expect(n.lastAction!.drawn).toHaveLength(color === "yellow" ? 1 : 0);
  },
);
it("爆弾は枠を消費して消え、死後は残り抽選を行わず、補充時に再生成しない", () => {
  const s = setup("player", ["guard"]);
  s.player.bag = ["bomb", "red", "blue"];
  s.player.bagSlots = [0, 1, 3];
  s.player.hp = 1;
  s.seed = 0;
  const tokens = draw(s, "player", 3);
  expect(tokens).toHaveLength(1);
  expect(s.result).toBe("boss");
  expect(s.player.bag).toEqual(["red", "blue"]);
  const seed = s.seed;
  expect(draw(s, "player", 1)).toEqual([]);
  expect(s.seed).toBe(seed);
  const living = setup("player", ["guard"]);
  living.player.bag = ["bomb"];
  living.player.bagSlots = [0];
  living.player.barrier = 2;
  expect(draw(living, "player", 1)[0].color).toBe("bomb");
  expect(living.player.hp).toBe(37);
  expect(living.player.barrier).toBe(0);
  expect(draw(living, "player", 9).some((m) => m.color === "bomb")).toBe(false);
});
it("ボスの爆弾予告は先行時に爆発せず、開始時に1枠だけ爆発して残り2枠を引く", () => {
  const s = setup("player", ["guard"]);
  s.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  const hp = s.boss.hp;
  const n = endTurn(s, []);
  expect(n.boss.hp).toBe(hp - 5);
  expect(n.phase).toBe("drawing");
  expect(n.boss.drawn).toHaveLength(3);
  expect(n.boss.mana).toHaveLength(2);
  expect(s.boss.hp).toBe(hp);
});
it("分岐術の追加抽選で爆発死したら、終了後に攻撃・バリアを解決して勝敗を変えない", () => {
  const s = mana(setup("player", ["branch"]), ["yellow", "yellow"]);
  s.player.bag = ["bomb"];
  s.player.bagSlots = [0];
  s.player.hp = 1;
  s.boss.hp = 4;
  const n = use(s, "branch", [100, 101]);
  expect(n.result).toBe("boss");
  expect(n.boss.hp).toBe(4);
  expect(n.player.barrier).toBe(0);
  expect(n.lastAction!.drawn).toHaveLength(1);
  expect(use(n, "branch", [100, 101])).toBe(n);
});
it("白マナも通常どおり保存・翌自ターン使用でき、再保存はできない", () => {
  const s = mana(setup("player", ["slash"]), ["white"]);
  let n = finishDrawing(endTurn(s, [100]));
  n = pass(n);
  expect(n.player.mana.find((m) => m.id === 100)).toMatchObject({
    color: "white",
    old: true,
  });
  expect(endTurn(n, [100])).toBe(n);
  expect(use(n, "slash", [100], { whiteColors: { 100: "red" } }).boss.hp).toBe(
    35,
  );
});

it("直接ダメージ0の防御は増幅と残心を両方保留し、次の攻撃で倍率→固定加算を適用する", () => {
  let s = mana(
    setup("player", [
      "intercept",
      "zanshin",
      "amplify",
      "guard",
      "slash",
    ]),
    ["blue", "blue", "blue"],
  );
  s = use(use(s, "intercept"), "zanshin");
  s = pass(pass(s));
  s = use(mana(s, ["yellow", "yellow", "blue", "red"]), "amplify", [100, 101]);
  s = use(s, "guard", [102]);
  expect(s.player).toMatchObject({ amp: true, zanshinBonus: 8 });
  expect(s.boss.hp).toBe(40);
  s = use(s, "slash", [103]);
  expect(s.boss.hp).toBe(25);
  expect(s.player).toMatchObject({ amp: false, zanshinBonus: 0 });
});
it("追加抽選は袋をまたいで補充し、通常3枠→受け流し1枠の順を維持する", () => {
  let s = use(mana(setup("player", ["parry"]), ["blue"]), "parry");
  s = use(mana(pass(s), ["red"]), "slash");
  s.player.bag = ["red", "blue", "yellow"];
  s.player.bagSlots = [0, 3, 6];
  s = pass(s);
  expect(s.player.drawn).toHaveLength(4);
  expect(s.player.bag).toHaveLength(8);
  expect(
    s.player.drawn
      .slice(0, 3)
      .map((m) => m.color)
      .sort(),
  ).toEqual(["blue", "red", "yellow"]);
  expect(new Set(s.player.drawn.map((m) => m.id)).size).toBe(4);
});
it("ボス予告の爆弾で死亡したら残り2枠もAI行動も処理しない", () => {
  const s = setup("player", ["guard"]);
  s.boss.hp = 1;
  s.boss.drawn = [{ id: 999, color: "bomb", old: false }];
  const before = [...s.boss.bag],
    seed = s.seed,
    id = s.nextId;
  const n = endTurn(s, []);
  expect(n.result).toBe("player");
  expect(n.boss.bag).toEqual(before);
  expect(n.seed).toBe(seed);
  expect(n.nextId).toBe(id);
  expect(finishDrawing(n)).toBe(n);
});
it("再編を重ねた変更は各実スロットに累積し、一時白置換だけは次の補充へ残らない", () => {
  let s = mana(setup("player", ["reorganize"]), ["yellow"]);
  const p = reorganizationPreview(s).candidates[0],
    color = p.color === "red" ? "blue" : "red";
  s = use(s, "reorganize", [100], { targetId: p.id, color });
  const refill = [...s.player.refillBag!];
  changeBag(s, "player", 0, "white");
  draw(s, "player", s.player.bag.length);
  expect(
    draw(s, "player", 9)
      .map((m) => m.color)
      .sort(),
  ).toEqual([...refill].sort());
  s = pass(pass(s));
  s = mana(s, ["yellow"]);
  const next = reorganizationPreview(s).candidates[0],
    nextColor = next.color === "yellow" ? "blue" : "yellow";
  s = use(s, "reorganize", [100], { targetId: next.id, color: nextColor });
  expect(s.player.refillBag![next.id]).toBe(nextColor);
  for (let i = 0; i < refill.length; i++)
    if (i !== next.id) expect(s.player.refillBag![i]).toBe(refill[i]);
  draw(s, "player", s.player.bag.length);
  draw(s, "player", 1);
  expect(s.log.some((line) => line.includes("袋を補充（"))).toBe(true);
});
