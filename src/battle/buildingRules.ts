import { M2_CARDS, STYLES, type Card, type Style } from "./rules";

// 固定初期試遊の定義を変更せず、構築PoCで使う効果だけを差し替える。
export const BUILDING_CARDS: readonly Card[] = [
  ...M2_CARDS.map((c) => {
    switch (c.id) {
      case "slash": return { ...c, damage: 5 };
      case "heavy": return { ...c, damage: 11 };
      case "guard": return { ...c, barrier: 4 };
      case "intercept": return { ...c, barrier: 5 };
      case "barrierRelease":
        return {
          ...c, damage: 8,
          description: "8＋使用直前の自分のバリア量のダメージ。元のバリアをすべて消費。上限なし。バリア0でも8ダメージ。敵のバリアは通常どおり適用。迎撃待機は解除しない。",
        };
      case "barrierExtension":
        return {
          ...c, barrier: 3,
          description: "バリア3を獲得。次の相手ターン終了時に残った全バリアを次の自ターンへ1回だけ持ち越す。0なら持ち越さない。防御・迎撃のバリアも対象。迎撃待機は延長しない。さらに持ち越すには次の自ターンで再使用する。",
        };
      case "ignite":
        return {
          ...c, damage: 1,
          description: "1ダメージ。次カードで支払った赤マナ1個を返却。赤なしでも待機を消費。ターン終了で失効。",
        };
      case "deprive":
        return {
          ...c, damage: 5,
          description: "5ダメージ。敵の保存マナ1個を選んで破壊。保存マナがなければバリア4。",
        };
      case "branch":
        return {
          ...c,
          description: "任意枠の色で分岐。赤：8ダメージ／青：バリア7／黄：4ダメージ＋バリア3＋マナ1個抽選。追加マナは保存可能。",
        };
      case "amplify":
        return {
          ...c,
          ampMultiplier: 1.5,
          description: "次に使う正の基礎直接ダメージを1.5倍（切捨て）。バリアは強化しない。攻撃しないカードでは消費せず、次の自ターン終了まで有効。未消費中は再使用不可。",
        };
      default: return c;
    }
  }),
  {
    id: "chainSlash",
    name: "連刃",
    cost: ["red"],
    damage: 4,
    barrier: 0,
    counter: 0,
    icon: "⚔",
    description:
      "4ダメージ。同じ自ターンで先に別カードの直接ダメージにより敵HP・バリアを減らしていれば7ダメージ。反撃・爆発は含まない。",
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
      "4＋同じ自ターンで先に使った別カードの枚数×4ダメージ。補助・防御も数える。",
  },
  {
    id: "royalSlash",
    name: "王断",
    cost: ["red", "red", "red"],
    damage: 18,
    barrier: 0,
    counter: 0,
    icon: "⚔",
    description: "18ダメージ。",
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
    damage: 3,
    barrier: 0,
    counter: 0,
    icon: "⚒",
    description:
      "3＋使用直前の自分のバリアの半分（切捨て）、合計上限10ダメージ。自分のバリアは消費しない。迎撃待機・結界展延も維持する。",
  },
  {
    id: "parry",
    name: "受け流し",
    cost: ["blue"],
    damage: 0,
    barrier: 3,
    counter: 0,
    icon: "⬡",
    description:
      "バリア3。次の相手ターンで攻撃カードの直接ダメージをバリアで1以上吸収すれば、次の自ターンに通常抽選後1個追加抽選。1回限り。爆発・反撃は対象外。",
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
      "敵の現在の袋の爆弾以外1個をランダムに爆弾へ置換。抽選枠1個を消費して爆発し、本人に5ダメージ（バリア適用）。予告・手元・プールは対象外。敵の袋・予告・抽選待ちに未解決爆弾が計2個ある場合と空袋では使用不可。",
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
    damage: 15,
    barrier: 0,
    counter: 0,
    icon: "◇",
    description:
      "この自ターンで赤1・青1・黄1の単色カードを別々に使用済みなら使用可能（自身は除く）。15ダメージ後、自分の袋の通常色1個をランダムに白へ置換。空袋は補充、通常色がなければ生成省略。白は任意の1色として1個分支払える。",
  },
];
export const BUILDING_RULES = { bombDamage: 5, bombLimit: 2 };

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
// 固定試遊のSTYLESは保持し、構築PoCだけ護壁解放を交換候補へ回す。
const guardInitialDeck = ["slash", "guard", "intercept", "shieldStrike", "barrierExtension"];
export const buildingDeck = (style: Style) =>
  (style === "護" ? guardInitialDeck : STYLES[style])
    .map((id) => BUILDING_CARDS.find((c) => c.id === id)!);
