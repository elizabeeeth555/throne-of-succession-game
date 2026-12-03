namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カードを使う要求。どのカードにも共通の部分（個体・枠ごとの支払い）と、カード固有の選択に分ける（M4-BAT-001）。
/// </summary>
/// <param name="Card">使う手札の個体。</param>
/// <param name="Payment">印字コストの左から右の各枠に割り当てる実マナのID。枠と同じ順に並べる。</param>
/// <param name="Choice">カード固有の選択。型はカードの効果が定義する。選択を受け付けないカードでは null。</param>
public sealed record PlayRequest(CardInstanceId Card, IReadOnlyList<ManaId> Payment, CardChoice? Choice = null);
