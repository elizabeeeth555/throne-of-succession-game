using System.Reflection;
using System.Reflection.Emit;
using ThroneOfSuccession.Core.Cards;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests;

public class CoreIndependenceTests
{
    private const string CombatNamespace = "ThroneOfSuccession.Core.Combat";
    private const string CardsNamespace = "ThroneOfSuccession.Core.Cards";

    // コアはゲームエンジンから独立させる方針（PROJECT「Godot＋C#版の実装方針」）。
    // 誤ってGodotを参照したらここで落とす。特定の型に左右されないよう、型ではなくアセンブリ名で読む。
    [Fact]
    public void コアはGodotのアセンブリを参照しない()
    {
        var core = Assembly.Load("ThroneOfSuccession.Core");

        var referenced = core.GetReferencedAssemblies();

        Assert.NotEmpty(referenced);
        Assert.DoesNotContain(referenced, name => name.Name!.StartsWith("Godot", StringComparison.OrdinalIgnoreCase));
    }

    // 依存は「カード側 → 戦闘側」の一方向（採用した構造案、Issue #14）。戦闘の共通土台は具体的なカードを知らない。
    // 同じアセンブリ内ではコンパイラが強制しないので、シグネチャとメソッド本体のILの両方を調べる。
    [Fact]
    public void 戦闘側の型はカード側の型を参照しない()
    {
        var references = ReferencesFrom(CombatNamespace)
            .Where(r => IsIn(r.Target, CardsNamespace))
            .Select(r => $"{r.From} → {r.Target.FullName}")
            .Distinct();

        Assert.Empty(references);
    }

    // 上のテストが何も検出できずに素通りしていないことの確認。逆向き（カード側 → 戦闘側）の参照は実際にあるので、検出できるはず。
    [Fact]
    public void 依存の検出はシグネチャとメソッド本体の参照を見つけられる()
    {
        var references = ReferencesFrom(CardsNamespace).Where(r => IsIn(r.Target, CombatNamespace)).ToArray();

        // シグネチャ：CardCatalog.Get の戻り値
        Assert.Contains(references, r => r.Target == typeof(CardDefinition) && r.From.EndsWith(".Get"));
        // メソッド本体：静的初期化で CardDefinition のコンストラクタを呼んでいる
        Assert.Contains(references, r => r.Target == typeof(CardDefinition) && r.From.EndsWith(".cctor"));
        Assert.Contains(references, r => r.Target == typeof(CardId) && r.From.Contains(nameof(CardCatalog)));
    }

    private static bool IsIn(Type type, string ns) =>
        type.Namespace is { } name && (name == ns || name.StartsWith(ns + ".", StringComparison.Ordinal));

    private const BindingFlags AllDeclared =
        BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static | BindingFlags.DeclaredOnly;

    /// <summary>指定した名前空間の型（入れ子・コンパイラ生成の型を含む）が参照する型を、参照元とともに列挙する。</summary>
    private static IEnumerable<(string From, Type Target)> ReferencesFrom(string ns)
    {
        var types = typeof(Battle).Assembly.GetTypes().Where(t => IsIn(t, ns));
        foreach (var type in types)
        {
            var owner = type.FullName!;
            foreach (var t in Expand(type.BaseType).Concat(type.GetInterfaces().SelectMany(Expand)))
            {
                yield return (owner, t);
            }

            foreach (var field in type.GetFields(AllDeclared))
            {
                foreach (var t in Expand(field.FieldType))
                {
                    yield return ($"{owner}.{field.Name}", t);
                }
            }

            foreach (var property in type.GetProperties(AllDeclared))
            {
                foreach (var t in Expand(property.PropertyType))
                {
                    yield return ($"{owner}.{property.Name}", t);
                }
            }

            var methods = type.GetMethods(AllDeclared).Cast<MethodBase>().Concat(type.GetConstructors(AllDeclared));
            foreach (var method in methods)
            {
                var from = $"{owner}.{method.Name.TrimStart('.')}";
                var signature = method.GetParameters().Select(p => p.ParameterType)
                    .Concat(method is MethodInfo info ? [info.ReturnType] : []);
                foreach (var t in signature.SelectMany(Expand))
                {
                    yield return (from, t);
                }

                foreach (var t in BodyReferences(method).SelectMany(Expand))
                {
                    yield return (from, t);
                }
            }
        }
    }

    /// <summary>型そのものと、配列・参照・ジェネリックの型引数に現れる型。</summary>
    private static IEnumerable<Type> Expand(Type? type)
    {
        if (type is null || type.IsGenericParameter)
        {
            yield break;
        }

        if (type.HasElementType)
        {
            foreach (var t in Expand(type.GetElementType()))
            {
                yield return t;
            }

            yield break;
        }

        yield return type;
        if (type.IsConstructedGenericType)
        {
            foreach (var t in type.GetGenericArguments().SelectMany(Expand))
            {
                yield return t;
            }
        }
    }

    private static readonly Dictionary<short, OpCode> OpCodesByValue = typeof(OpCodes)
        .GetFields(BindingFlags.Public | BindingFlags.Static)
        .Select(f => (OpCode)f.GetValue(null)!)
        .ToDictionary(op => op.Value);

    /// <summary>メソッド本体のILで、型・フィールド・メソッドのトークンが指す型（宣言している型を含む）。</summary>
    private static IEnumerable<Type> BodyReferences(MethodBase method)
    {
        var il = method.GetMethodBody()?.GetILAsByteArray();
        if (il is null)
        {
            yield break;
        }

        var module = method.Module;
        var typeArgs = method.DeclaringType is { IsGenericType: true } d ? d.GetGenericArguments() : null;
        var methodArgs = method.IsGenericMethod ? method.GetGenericArguments() : null;
        var position = 0;
        while (position < il.Length)
        {
            short value = il[position++];
            if (value == 0xFE)
            {
                value = (short)(0xFE00 | il[position++]);
            }

            var opCode = OpCodesByValue[value];
            switch (opCode.OperandType)
            {
                case OperandType.InlineType:
                case OperandType.InlineField:
                case OperandType.InlineMethod:
                case OperandType.InlineTok:
                    var token = BitConverter.ToInt32(il, position);
                    position += 4;
                    var member = module.ResolveMember(token, typeArgs, methodArgs);
                    switch (member)
                    {
                        case Type type:
                            yield return type;
                            break;
                        case FieldInfo field:
                            yield return field.DeclaringType!;
                            yield return field.FieldType;
                            break;
                        case MethodBase called:
                            yield return called.DeclaringType!;
                            if (called is MethodInfo calledInfo)
                            {
                                yield return calledInfo.ReturnType;
                                foreach (var arg in calledInfo.IsGenericMethod ? calledInfo.GetGenericArguments() : [])
                                {
                                    yield return arg;
                                }
                            }

                            break;
                    }

                    break;
                case OperandType.InlineSwitch:
                    var count = BitConverter.ToInt32(il, position);
                    position += 4 + (4 * count);
                    break;
                default:
                    position += OperandSize(opCode.OperandType);
                    break;
            }
        }
    }

    private static int OperandSize(OperandType type) => type switch
    {
        OperandType.InlineNone => 0,
        OperandType.ShortInlineBrTarget or OperandType.ShortInlineI or OperandType.ShortInlineVar => 1,
        OperandType.InlineVar => 2,
        OperandType.InlineI8 or OperandType.InlineR => 8,
        _ => 4,
    };
}
