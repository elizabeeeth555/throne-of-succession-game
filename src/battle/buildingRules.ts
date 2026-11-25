import { M2_CARDS, STYLES, type Card, type Style } from "./rules";

// 固定初期試遊の定義を変更せず、構築PoCで使う効果だけを差し替える。
export const BUILDING_CARDS: readonly Card[] = [
  ...M2_CARDS.map((c) =>
    c.id === "amplify"
      ? {
          ...c,
          ampMultiplier: 1.5,
          description:
            "次に使う正の基礎直接ダメージを1.5倍（切捨て）。バリアは強化しない。攻撃しないカードでは消費せず、次の自ターン終了まで有効。未消費中は再使用不可。",
        }
      : c,
  ),
  {
    id: "chainSlash",
    name: "連刃",
    cost: ["red"],
    damage: 4,
    barrier: 0,
    counter: 0,
    icon: "⚔",
    description:
      "4ダメージ。同じ自ターンで先に別カードの直接ダメージにより敵HP・バリアを減らしていれば8ダメージ。反撃・爆発は含まない。",
  },
  {
    id: "finisher",
    name: "終撃",
    cost: ["red", "red"],
    damage: 4,
    barrier: 0,
    counter: 0,
    icon: "✹",
    description:
      "4＋同じ自ターンで先に使った別カードの枚数×5ダメージ。補助・防御も数える。",
  },
  {
    id: "royalSlash",
    name: "王断",
    cost: ["red", "red", "red"],
    damage: 22,
    barrier: 0,
    counter: 0,
    icon: "⚔",
    description: "22ダメージ。",
  },
  {
    id: "zanshin",
    name: "残心",
    cost: ["blue"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "◇",
    description:
      "迎撃待機中のみ使用可能。次の相手ターン終了時の反撃残量を、次の自ターンの最初の正の直接ダメージに1回加算。増幅の後に加算。次の自ターン終了で失効。迎撃待機は延長しない。",
  },
  {
    id: "shieldStrike",
    name: "盾打",
    cost: ["red"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "⚒",
    description:
      "使用直前の自分のバリアの半分（切捨て、上限10）ダメージ。値の確定後にバリアを最大2消費。0ダメージでは増幅・残心を消費しない。",
  },
  {
    id: "parry",
    name: "受け流し",
    cost: ["blue"],
    damage: 0,
    barrier: 4,
    counter: 0,
    icon: "⬡",
    description:
      "バリア4。次の相手ターンで攻撃カードの直接ダメージをバリアで1以上吸収すれば、次の自ターンに通常抽選後1個追加抽選。1回限り。爆発・反撃は対象外。",
  },
  {
    id: "bombard",
    name: "爆撃",
    cost: ["yellow", "red"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "✹",
    description:
      "敵の現在の袋の爆弾以外1個をランダムに爆弾へ置換。抽選枠1個を消費して爆発し、本人に2ダメージ（バリア適用）。予告・手元・プールは対象外。敵の未解決爆弾がある場合と空袋では使用不可。",
  },
  {
    id: "reorganize",
    name: "再編",
    cost: ["yellow"],
    damage: 0,
    barrier: 0,
    counter: 0,
    icon: "♮",
    description:
      "自分の袋からランダム提示された最大2個のうち1個を別の通常色へ変更。白・爆弾も変更可能。その1個の変更だけを現在の袋と同戦闘の補充構成へ反映。空袋なら補充して提示。",
  },
  {
    id: "tricolor",
    name: "三原色",
    cost: ["yellow"],
    damage: 10,
    barrier: 0,
    counter: 0,
    icon: "◇",
    description:
      "この自ターンで赤1・青1・黄1の単色カードを別々に使用済みなら使用可能（自身は除く）。10ダメージ後、自分の袋の通常色1個をランダムに白へ置換。空袋は補充、通常色がなければ生成省略。白は任意の1色として1個分支払える。",
  },
];
// 内部の候補保証にだけ用いる。カード色や画面の分類には使わない。
export const CARD_STYLES: Record<Style, readonly string[]> = {
  力: ["slash", "heavy", "ignite", "chainSlash", "finisher", "royalSlash"],
  護: [
    "guard",
    "intercept",
    "barrierRelease",
    "barrierExtension",
    "zanshin",
    "shieldStrike",
    "parry",
  ],
  技: [
    "amplify",
    "tune",
    "deprive",
    "branch",
    "bombard",
    "reorganize",
    "tricolor",
  ],
};
export const buildingDeck = (style: Style) =>
  STYLES[style].map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
