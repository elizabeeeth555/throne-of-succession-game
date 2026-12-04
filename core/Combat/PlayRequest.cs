namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード・固有行動を使う要求。どれにも共通の部分（使うもの・枠ごとの支払い）と、固有の選択に分ける（M4-BAT-001）。
/// </summary>
/// <param name="Playable">使うもの（手札の個体ID、または固有行動のID）。</param>
/// <param name="Payment">印字コストの左から右の各枠に割り当てる実マナのID。枠と同じ順に並べる。</param>
/// <param name="Choice">固有の選択。型は効果が定義する。選択を受け付けないものでは null。</param>
public sealed record PlayRequest(PlayableId Playable, IReadOnlyList<ManaId> Payment, CardChoice? Choice = null);
