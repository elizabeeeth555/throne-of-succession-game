using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Content.Run;

/// <summary>保存データを読むときの照合先（M4-RUN-004）：今のゲームの中身の敵の候補・カードの定義・刻印の文。</summary>
public static class SaveContent
{
    public static RunSaveContent Current { get; } = new(EnemyRoster.Encounters, CardCatalog.Contains, InscriptionText.CanDescribe);
}
