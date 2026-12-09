using System.Text.Json.Nodes;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Run;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// 自動保存・中断再開（M4-RUN-004）：保存地点、保存と復元、破損・版違いの扱い。
public class RunSaveTests
{
    private const int Seeds = 50;

    [Fact]
    public void 保存地点はラン開始直後と戦闘開始前とマップ復帰時でイベント中は保存せずラン終了で削除する()
    {
        var run = Start(seed: 3);
        Assert.Equal(RunSaveAction.Write, RunSave.ActionFor(run));

        MoveNext(run);
        Assert.Equal(RunPhase.Battle, run.Phase);
        Assert.Equal(RunSaveAction.Write, RunSave.ActionFor(run));

        Clear(run);
        Assert.Equal(RunSaveAction.Write, RunSave.ActionFor(run));

        MoveNext(run);
        Assert.Equal(RunPhase.Event, run.Phase);
        Assert.Equal(RunSaveAction.Keep, RunSave.ActionFor(run));

        run.Retire();
        Assert.Equal(RunSaveAction.Delete, RunSave.ActionFor(run));
    }

    [Fact]
    public void 保存地点でないときは保存データを作らない()
    {
        var run = Start();
        MoveNext(run);
        Clear(run);
        MoveNext(run);

        Assert.Throws<InvalidOperationException>(() => RunSave.Write(run));

        run.Retire();
        Assert.Throws<InvalidOperationException>(() => RunSave.Write(run));
    }

    [Fact]
    public void ラン開始直後の保存から同じ状態に戻る()
    {
        var run = Start(seed: 7, style: CardStyle.Technique);
        run.AddPlayTime(TimeSpan.FromSeconds(83.5));

        var restored = Load(RunSave.Write(run));

        Assert.Equal(run.Hero, restored.Hero);
        Assert.Equal(run.Hp, restored.Hp);
        Assert.Equal(run.Gold, restored.Gold);
        Assert.Equal(run.Deck, restored.Deck);
        Assert.Equal(run.Reserve, restored.Reserve);
        Assert.Equal(run.Bag, restored.Bag);
        Assert.Equal(run.Inscription, restored.Inscription);
        Assert.Equal(run.Map.Nodes, restored.Map.Nodes);
        Assert.Empty(restored.Route);
        Assert.Null(restored.CurrentEncounter);
        Assert.Null(restored.LastNormalEnemy);
        Assert.Equal(0, restored.Defeated);
        Assert.Equal(TimeSpan.FromSeconds(83.5), restored.PlayTime);
        Assert.Equal(RunPhase.Map, restored.Phase);
        Assert.Equal(run.RandomState, restored.RandomState);
    }

    [Fact]
    public void 戦闘開始前の保存から戻すと確定した敵と戦闘の種を引き直さずに戦闘を始められる()
    {
        var run = Start(seed: 11);
        MoveNext(run);
        Clear(run, hpLoss: 6);
        while (run.Phase != RunPhase.Battle)
        {
            MoveNext(run);
            if (run.Phase == RunPhase.Event)
            {
                Clear(run);
            }
        }

        var restored = Load(RunSave.Write(run));

        Assert.Equal(RunPhase.Battle, restored.Phase);
        Assert.Equal(run.CurrentEncounter, restored.CurrentEncounter);
        Assert.Equal(run.Route, restored.Route);
        Assert.Equal(run.LastNormalEnemy, restored.LastNormalEnemy);
        Assert.Equal(run.Hp, restored.Hp);
        Assert.Equal(run.Defeated, restored.Defeated);
        var expected = run.CreateHeroSetup(CardCatalog.Get);
        var actual = restored.CreateHeroSetup(CardCatalog.Get);
        Assert.Equal(expected.Hp, actual.Hp);
        Assert.Equal(expected.BagComposition, actual.BagComposition);
        Assert.Equal(expected.Playables.Select(p => p.Key), actual.Playables.Select(p => p.Key));
    }

    [Fact]
    public void どの保存地点から戻しても同じ操作で同じ経過になる()
    {
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var run = Start(seed);
            var step = 0;
            while (run.Phase != RunPhase.Ended)
            {
                var lane = (int)((seed + (ulong)step) % 3);
                if (RunSave.ActionFor(run) == RunSaveAction.Write)
                {
                    var text = RunSave.Write(run);
                    var restored = Load(text);
                    Assert.Equal(text, RunSave.Write(restored));

                    // 戻したランと元のランを同じ操作で1歩進め、同じ状態になること（抽選を引き直さない）。
                    Advance(run, lane);
                    Advance(restored, lane);
                    Assert.Equal(Snapshot(run), Snapshot(restored));
                }
                else
                {
                    Advance(run, lane);
                }

                step++;
            }
        }
    }

    [Fact]
    public void 保存データは形式名と版を持つ()
    {
        var json = JsonNode.Parse(RunSave.Write(Start()))!;

        Assert.Equal(RunSave.Format, (string?)json["format"]);
        Assert.Equal(RunSave.Version, (int?)json["version"]);
    }

    [Theory]
    [InlineData("")]
    [InlineData("   ")]
    [InlineData("{")]
    [InlineData("not json")]
    [InlineData("[]")]
    [InlineData("null")]
    [InlineData("{}")]
    [InlineData("{\"format\":\"other.game\",\"version\":1}")]
    [InlineData("{\"format\":\"throne-of-succession.run\"}")]
    [InlineData("{\"format\":\"throne-of-succession.run\",\"version\":\"1\"}")]
    [InlineData("{\"format\":\"throne-of-succession.run\",\"version\":1}")]
    public void 読めない保存データは破損として扱う(string text)
    {
        var result = RunSave.Read(text, SaveContent.Current);

        Assert.Equal(RunSaveStatus.Corrupt, result.Status);
        Assert.Null(result.Run);
        Assert.False(string.IsNullOrEmpty(result.Problem));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(2)]
    public void 版が違う保存データは版違いとして扱う(int version)
    {
        var json = JsonNode.Parse(RunSave.Write(Start()))!;
        json["version"] = version;

        var result = RunSave.Read(json.ToJsonString(), SaveContent.Current);

        Assert.Equal(RunSaveStatus.VersionMismatch, result.Status);
        Assert.Null(result.Run);
    }

    public static TheoryData<string> Tamperings =>
    [
        "必須項目の欠け",
        "知らない項目",
        "nullを許さない項目のnull",
        "数でない値",
        "定義にない段階の名前",
        "定義にない色の数値",
        "定義にないカード",
        "書式の正しくないID",
        "デッキの空の要素",
        "HPが0",
        "HPが最大超え",
        "所持金が負",
        "デッキの枚数違い",
        "同じ個体IDのカード",
        "空の恒久袋",
        "定義にない刻印",
        "マスの種類の書き換え",
        "エリートの敵の書き換え",
        "マスの欠け",
        "つながらない道順",
        "確定内容と現在地の食い違い",
        "候補にない通常戦の敵",
        "イベント中の段階",
        "撃破数の食い違い",
        "乱数の状態がすべて0",
        "乱数の状態の数の違い",
        "負のプレイ時間",
    ];

    [Theory]
    [MemberData(nameof(Tamperings))]
    public void 中身が壊れた保存データは破損として扱い例外を投げない(string tampering)
    {
        var run = Start(seed: 5);
        MoveNext(run);
        Clear(run);
        var json = JsonNode.Parse(RunSave.Write(run))!.AsObject();
        Tamper(json, tampering);

        var result = RunSave.Read(json.ToJsonString(), SaveContent.Current);

        Assert.Equal(RunSaveStatus.Corrupt, result.Status);
        Assert.Null(result.Run);
    }

    private static void Tamper(JsonObject json, string tampering)
    {
        switch (tampering)
        {
            case "必須項目の欠け":
                json.Remove("hp");
                break;
            case "知らない項目":
                json["extra"] = 1;
                break;
            case "nullを許さない項目のnull":
                json["hero"]!["name"] = null;
                break;
            case "数でない値":
                json["gold"] = "many";
                break;
            case "定義にない段階の名前":
                json["phase"] = "Shop";
                break;
            case "定義にない色の数値":
                json["bag"]![0]!["color"] = 9;
                break;
            case "定義にないカード":
                json["deck"]![0]!["card"] = "unknown_card";
                break;
            case "書式の正しくないID":
                json["deck"]![0]!["card"] = "Not An Id";
                break;
            case "デッキの空の要素":
                json["deck"]![0] = null;
                break;
            case "HPが0":
                json["hp"] = 0;
                break;
            case "HPが最大超え":
                json["hp"] = RunState.MaxHp + 1;
                break;
            case "所持金が負":
                json["gold"] = -1;
                break;
            case "デッキの枚数違い":
                json["deck"]!.AsArray().RemoveAt(0);
                break;
            case "同じ個体IDのカード":
                json["deck"]![1]!["id"] = json["deck"]![0]!["id"]!.GetValue<int>();
                break;
            case "空の恒久袋":
                json["bag"] = new JsonArray();
                break;
            case "定義にない刻印":
                json["inscription"]!["effect"] = "unknown_effect";
                break;
            case "マスの種類の書き換え":
                Node(json, row: 9)["kind"] = "HealingSpring";
                break;
            case "エリートの敵の書き換え":
                Node(json, row: 10)["enemy"] = EnemyIdOf(King);
                break;
            case "マスの欠け":
                json["map"]!.AsArray().RemoveAt(json["map"]!.AsArray().Count - 1);
                break;
            case "つながらない道順":
                json["route"]![0]!["row"] = 2;
                break;
            case "確定内容と現在地の食い違い":
                json["encounter"]!["row"] = 2;
                break;
            case "候補にない通常戦の敵":
                json["encounter"]!["enemy"] = EnemyIdOf(King);
                break;
            case "イベント中の段階":
                json["phase"] = "Event";
                break;
            case "撃破数の食い違い":
                json["defeated"] = 0;
                break;
            case "乱数の状態がすべて0":
                json["random"] = new JsonArray(0, 0, 0, 0);
                break;
            case "乱数の状態の数の違い":
                json["random"]!.AsArray().RemoveAt(0);
                break;
            case "負のプレイ時間":
                json["playTimeTicks"] = -1;
                break;
            default:
                throw new ArgumentOutOfRangeException(nameof(tampering), tampering, null);
        }
    }

    private static JsonObject Node(JsonObject json, int row) =>
        json["map"]!.AsArray().Select(n => n!.AsObject()).First(n => n["row"]!.GetValue<int>() == row);

    private static string EnemyIdOf(EnemyId id) => id.Value;

    private static RunState Load(string text)
    {
        var result = RunSave.Read(text, SaveContent.Current);
        Assert.True(result.Status == RunSaveStatus.Loaded, result.Problem);
        return result.Run!;
    }

    /// <summary>次の1歩：マップでは指定した枝（なければ最初の枝）へ入り、戦闘・イベントのマスでは終える。</summary>
    private static void Advance(RunState run, int lane)
    {
        if (run.Phase == RunPhase.Map)
        {
            MoveNext(run, lane);
        }
        else
        {
            Clear(run, hpLoss: 3);
        }
    }

    /// <summary>比較用の状態。保存地点でない段階（イベント中・終了後）も比べられるよう、保存データを使わずに値を並べる。</summary>
    private static string Snapshot(RunState run) => string.Join(
        "|",
        run.Hp,
        run.Gold,
        run.Phase,
        run.Outcome,
        run.Defeated,
        run.LastNormalEnemy,
        run.CurrentEncounter,
        string.Join(",", run.Route),
        run.RandomState,
        run.PlayTime.Ticks);
}
