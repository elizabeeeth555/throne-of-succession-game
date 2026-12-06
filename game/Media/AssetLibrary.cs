using Godot;

namespace ThroneOfSuccession.Game.Media;

/// <summary>
/// 素材（立ち絵・カード絵・効果音・曲）を引く1か所。画面の部品はファイルを直接指さず、ここからIDで引く。
/// 未設定・ファイルなし・読み込み失敗なら null を返し、部品は仮の表示（色の四角・無音）で動く。
/// 素材の有無は表示だけに効き、戦闘の進行・乱数・勝敗には関わらない（core・content は素材を参照しない）。
/// </summary>
/// <remarks>
/// 差し替え方：ファイルを <c>game/assets/</c> の下（<c>portraits/</c>・<c>cards/</c>・<c>se/</c>・<c>bgm/</c>）に置き、
/// <see cref="Paths"/> に「ID → res:// のパス」を1行足す。IDの作り方は <see cref="AssetIds"/>。
/// </remarks>
public static class AssetLibrary
{
    /// <summary>IDから素材ファイルへの対応づけ。例：<c>["portrait.soot_blade_sentry"] = "res://assets/portraits/soot_blade_sentry.png"</c>。</summary>
    private static readonly Dictionary<string, string> Paths = new()
    {
    };

    private static readonly Dictionary<string, Resource?> Cache = [];
    private static readonly HashSet<string> Warned = [];

    /// <summary>画像を引く。なければ null。</summary>
    public static Texture2D? Texture(string id) => Load(id) as Texture2D;

    /// <summary>音を引く。なければ null。</summary>
    public static AudioStream? Audio(string id) => Load(id) as AudioStream;

    private static Resource? Load(string id)
    {
        if (Cache.TryGetValue(id, out var cached))
        {
            return cached;
        }

        Resource? resource = null;
        if (Paths.TryGetValue(id, out var path))
        {
            // 対応づけがあるのに読めないのは差し替えの誤りなので、仮の表示で動かしつつ1回だけ知らせる。
            if (!ResourceLoader.Exists(path))
            {
                WarnOnce(id, $"素材 {id} のファイル {path} がありません。仮の表示にします。");
            }
            else
            {
                resource = ResourceLoader.Load(path);
                if (resource is null)
                {
                    WarnOnce(id, $"素材 {id} のファイル {path} を読み込めませんでした。仮の表示にします。");
                }
            }
        }

        Cache[id] = resource;
        return resource;
    }

    private static void WarnOnce(string id, string message)
    {
        if (Warned.Add(id))
        {
            GD.PushWarning(message);
        }
    }
}
