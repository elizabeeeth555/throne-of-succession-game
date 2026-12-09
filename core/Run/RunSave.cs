using System.Text.Json;
using System.Text.Json.Serialization;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>ランの今の段階で、保存データ（端末内1枠）をどうするか（M4-RUN-004）。</summary>
public enum RunSaveAction
{
    /// <summary>保存地点にいるので、今の状態で上書きする。</summary>
    Write,

    /// <summary>保存地点ではない（イベント中）。前の保存地点のまま触らない。</summary>
    Keep,

    /// <summary>ランが終わったので削除する。</summary>
    Delete,
}

/// <summary>保存データを読んだ結果の種類。</summary>
public enum RunSaveStatus
{
    /// <summary>読めた。<see cref="RunSaveLoad.Run"/> から再開できる。</summary>
    Loaded,

    /// <summary>この形式として読めない、必須項目が欠ける、または値がランの状態として成り立たない。続きからは再開できない。</summary>
    Corrupt,

    /// <summary>形式の版が今の版と違う。続きからは再開できない。</summary>
    VersionMismatch,
}

/// <summary>保存データを読んだ結果。</summary>
/// <param name="Status">結果の種類。</param>
/// <param name="Run">読めたときの再開するラン。読めなければ null。</param>
/// <param name="Problem">読めなかった理由（調査用。画面にはそのまま出さない）。読めたときは null。</param>
public sealed record RunSaveLoad(RunSaveStatus Status, RunState? Run, string? Problem);

/// <summary>
/// 保存データの照合先：保存データの中のIDが今のゲームの中身にあるか。ないIDのまま再開すると、表示や戦闘の開始で定義を引けずに止まるため、読む時点で確かめる。
/// </summary>
/// <param name="Encounters">敵の候補（マップの敵・確定した敵の照合に使う）。</param>
/// <param name="IsKnownCard">カードの種類IDが定義にあるか。</param>
/// <param name="IsKnownInscription">刻印の条件・効果が定義にあるか。</param>
public sealed record RunSaveContent(EncounterTable Encounters, Func<CardId, bool> IsKnownCard, Func<Inscription, bool> IsKnownInscription);

/// <summary>
/// ランの自動保存・中断再開のルール（M4-RUN-004）：いつ保存するか（<see cref="ActionFor"/>）と、何をどの形で保存し、どう戻すか（<see cref="Write"/>・<see cref="Read"/>）。
/// ファイルの読み書きは呼び出し側が行う（書き込みは原子的に）。
/// <para>
/// 形式はUTF-8のJSONで、先頭に形式名と版を持つ。保存するのはランの状態（<see cref="RunState"/>）の値すべてで、マップ・入ったマスで確定した敵と種・乱数の状態を
/// そのまま持つので、戻したランは敵・イベント・抽選を引き直さない。
/// </para>
/// <para>
/// 版違い・破損の扱い：形式名が違う・JSONとして読めない・必須項目が欠ける・知らない項目がある・値の型や範囲が違う・ゲームの中身にないIDがある・
/// 保存地点として成り立たない値の組（道順がつながらない、段階とマスが合わないなど）は <see cref="RunSaveStatus.Corrupt"/>、
/// 版が今の版と違えば <see cref="RunSaveStatus.VersionMismatch"/> として返し、どちらも続きからは再開させない（例外は投げない）。
/// 古い版からの移行は行わない。
/// </para>
/// </summary>
public static class RunSave
{
    /// <summary>形式名。この形式のファイルかを見分ける。</summary>
    public const string Format = "throne-of-succession.run";

    /// <summary>形式の版。保存する値の構成・意味を変えたら上げる。</summary>
    public const int Version = 1;

    /// <summary>
    /// 今の段階で保存データをどうするか。保存地点はラン開始直後・戦闘開始前・マップ復帰時で、どれもマップを選ぶ段階か戦闘の開始待ちの段階にあたる。
    /// イベント中は保存しない（中断したら、そのマスに入る前の保存地点から再開する）。ランが終わったら削除する。
    /// </summary>
    public static RunSaveAction ActionFor(RunState run)
    {
        ArgumentNullException.ThrowIfNull(run);
        return run.Phase switch
        {
            RunPhase.Map or RunPhase.Battle => RunSaveAction.Write,
            RunPhase.Event => RunSaveAction.Keep,
            RunPhase.Ended => RunSaveAction.Delete,
            _ => throw new ArgumentOutOfRangeException(nameof(run), run.Phase, null),
        };
    }

    /// <summary>ランを保存データの文字列にする。</summary>
    /// <exception cref="InvalidOperationException">保存地点にいない場合（<see cref="ActionFor"/> が <see cref="RunSaveAction.Write"/> でない）。</exception>
    public static string Write(RunState run)
    {
        if (ActionFor(run) != RunSaveAction.Write)
        {
            throw new InvalidOperationException($"今の段階（{run.Phase}）は保存地点ではありません。");
        }

        var random = run.RandomState;
        var data = new RunSaveData(
            Format,
            Version,
            new HeroData(run.Hero.Style, run.Hero.Name, run.Hero.Appearance),
            run.Hp,
            run.Gold,
            [.. run.Deck.Select(ToData)],
            [.. run.Reserve.Select(ToData)],
            [.. run.Bag.Select(m => new ManaData(m.Id.Value, m.Color))],
            new InscriptionData(run.Inscription.Condition.Value, run.Inscription.ConditionColor, run.Inscription.Effect.Value),
            [.. run.Map.Nodes.Select(n => new NodeData(n.Id.Row, n.Id.Lane, n.Kind, n.Enemy?.Value))],
            [.. run.Route.Select(id => new PositionData(id.Row, id.Lane))],
            run.CurrentEncounter is { } e ? new EncounterData(e.Node.Row, e.Node.Lane, e.Enemy?.Value, e.Seed) : null,
            run.LastNormalEnemy?.Value,
            run.Defeated,
            run.PlayTime.Ticks,
            run.Phase,
            [random.S0, random.S1, random.S2, random.S3]);
        return JsonSerializer.Serialize(data, RunSaveJsonContext.Default.RunSaveData);
    }

    /// <summary>保存データの文字列からランを戻す。読めなければ理由を添えて返し、例外は投げない。</summary>
    public static RunSaveLoad Read(string text, RunSaveContent content)
    {
        ArgumentNullException.ThrowIfNull(text);
        ArgumentNullException.ThrowIfNull(content);
        try
        {
            var version = ReadVersion(text);
            if (version != Version)
            {
                return new RunSaveLoad(RunSaveStatus.VersionMismatch, null, $"形式の版が違います（保存データ {version}、今の版 {Version}）。");
            }

            var data = JsonSerializer.Deserialize(text, RunSaveJsonContext.Default.RunSaveData)
                ?? throw new InvalidDataException("保存データが空です。");
            return new RunSaveLoad(RunSaveStatus.Loaded, ToRun(data, content), null);
        }
        catch (Exception ex) when (ex is JsonException or InvalidDataException or ArgumentException or KeyNotFoundException)
        {
            // JsonException：形式・型・必須項目の不備。ArgumentException：IDの書式などの不備（IDの型の検証）。
            // InvalidDataException・KeyNotFoundException：値の組がランとして成り立たない。
            return new RunSaveLoad(RunSaveStatus.Corrupt, null, ex.Message);
        }
    }

    /// <summary>形式名を確かめてから版を読む。</summary>
    /// <exception cref="InvalidDataException">この形式のデータでない、または版が整数で書かれていない場合。</exception>
    private static int ReadVersion(string text)
    {
        using var document = JsonDocument.Parse(text);
        var root = document.RootElement;
        if (root.ValueKind != JsonValueKind.Object
            || !root.TryGetProperty("format", out var format)
            || format.ValueKind != JsonValueKind.String
            || format.GetString() != Format)
        {
            throw new InvalidDataException("この形式の保存データではありません。");
        }

        return root.TryGetProperty("version", out var version) && version.ValueKind == JsonValueKind.Number && version.TryGetInt32(out var value)
            ? value
            : throw new InvalidDataException("形式の版が読めません。");
    }

    private static RunState ToRun(RunSaveData data, RunSaveContent content)
    {
        // 配列の要素の null は JSON の読み込みでは弾かれないので、ここで確かめる。
        Require(data.Deck, "deck");
        Require(data.Reserve, "reserve");
        Require(data.Bag, "bag");
        Require(data.Map, "map");
        Require(data.Route, "route");
        if (data.Random.Length != 4)
        {
            throw new InvalidDataException("乱数の状態は4つの数です。");
        }

        if (!Enum.IsDefined(data.Hero.Style) || !Enum.IsDefined(data.Phase) || (data.Inscription.ConditionColor is { } color && !Enum.IsDefined(color)))
        {
            throw new InvalidDataException("流派・段階・色のいずれかが正しくありません。");
        }

        var deck = data.Deck.Select(ToCard).ToArray();
        var reserve = data.Reserve.Select(ToCard).ToArray();
        var unknown = deck.Concat(reserve).FirstOrDefault(c => !content.IsKnownCard(c.Card));
        if (unknown is not null)
        {
            throw new InvalidDataException($"定義にないカードがあります：{unknown.Card}");
        }

        var inscription = new Inscription(
            new InscriptionConditionId(data.Inscription.Condition),
            data.Inscription.ConditionColor,
            new InscriptionEffectId(data.Inscription.Effect));
        if (!content.IsKnownInscription(inscription))
        {
            throw new InvalidDataException("定義にない刻印です。");
        }

        var map = RunMap.Restore([.. data.Map.Select(n => new MapNode(new MapNodeId(n.Row, n.Lane), n.Kind, ToEnemy(n.Enemy)))], content.Encounters);
        var encounter = data.Encounter is { } e ? new Encounter(new MapNodeId(e.Row, e.Lane), ToEnemy(e.Enemy), e.Seed) : null;
        return RunState.Restore(
            new Hero(data.Hero.Style, data.Hero.Name, data.Hero.Appearance),
            data.Hp,
            data.Gold,
            deck,
            reserve,
            [.. data.Bag.Select(m => new PermanentMana(new PermanentManaId(m.Id), m.Color))],
            inscription,
            map,
            [.. data.Route.Select(p => new MapNodeId(p.Row, p.Lane))],
            encounter,
            ToEnemy(data.LastNormalEnemy),
            data.Defeated,
            TimeSpan.FromTicks(data.PlayTimeTicks),
            data.Phase,
            new RandomState(data.Random[0], data.Random[1], data.Random[2], data.Random[3]),
            content.Encounters);
    }

    private static CardData ToData(RunCard card) => new(card.Id.Value, card.Card.Value, card.IsUpgraded);

    private static RunCard ToCard(CardData card) => new(new CardInstanceId(card.Id), new CardId(card.Card), card.Upgraded);

    private static EnemyId? ToEnemy(string? id) => id is null ? null : new EnemyId(id);

    private static void Require<T>(IReadOnlyList<T> items, string name)
        where T : class
    {
        if (items.Any(item => item is null))
        {
            throw new InvalidDataException($"{name} に空の要素があります。");
        }
    }
}

// 保存データの形（版 RunSave.Version）。項目の追加・削除・意味の変更をしたら版を上げる。
internal sealed record RunSaveData(
    string Format,
    int Version,
    HeroData Hero,
    int Hp,
    int Gold,
    IReadOnlyList<CardData> Deck,
    IReadOnlyList<CardData> Reserve,
    IReadOnlyList<ManaData> Bag,
    InscriptionData Inscription,
    IReadOnlyList<NodeData> Map,
    IReadOnlyList<PositionData> Route,
    EncounterData? Encounter,
    string? LastNormalEnemy,
    int Defeated,
    long PlayTimeTicks,
    RunPhase Phase,
    ulong[] Random);

internal sealed record HeroData(CardStyle Style, string Name, string Appearance);

internal sealed record CardData(int Id, string Card, bool Upgraded);

internal sealed record ManaData(int Id, ManaColor Color);

internal sealed record InscriptionData(string Condition, ManaColor? ConditionColor, string Effect);

internal sealed record NodeData(int Row, int Lane, MapNodeKind Kind, string? Enemy);

internal sealed record PositionData(int Row, int Lane);

internal sealed record EncounterData(int Row, int Lane, string? Enemy, ulong Seed);

// 読み込みは厳しくする：必須項目の欠け・null を許さない項目の null・知らない項目は JsonException にする。
// 列挙は名前で書き、数値で書かれていても読み込み後に定義済みの値かを確かめる。
[JsonSourceGenerationOptions(
    PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase,
    UseStringEnumConverter = true,
    RespectRequiredConstructorParameters = true,
    RespectNullableAnnotations = true,
    UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
    WriteIndented = true)]
[JsonSerializable(typeof(RunSaveData))]
internal sealed partial class RunSaveJsonContext : JsonSerializerContext;
