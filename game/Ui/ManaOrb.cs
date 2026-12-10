using Godot;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Game.Ui;

/// <summary>
/// マナ1個・コストの枠1つの玉（M4-UI-001：円形・属性色、持越は角型枠、選択は金枠＋識別を隠さないチェック、袋の引き済み・敵の使用済みは中抜き）。
/// 表示だけで入力は受けない（押せる玉はボタンの子にする。使用済みの玉は表示名を出すため指したときだけ反応する）。
/// </summary>
public partial class ManaOrb : Control
{
    private const float FramePadding = 3f;

    private Color _fill = Colors.Gray;
    private float _diameter = 28f;
    private bool _isCarried;
    private bool _isSelected;
    private bool _isGhost;
    private bool _isEmpty;
    private bool _isAnySlot;
    private bool _isNext;
    private bool _isUndetermined;

    public ManaOrb()
    {
        MouseFilter = MouseFilterEnum.Ignore;
    }

    /// <summary>実マナの玉。持ち越し分は角型枠を付ける。</summary>
    public static ManaOrb ForMana(Mana mana, float diameter, bool selected = false) =>
        Create(Palette.Of(mana.Color), diameter, carried: mana.IsCarried, selected: selected);

    /// <summary>実マナの種類の玉（支払いの選択肢）。</summary>
    public static ManaOrb ForKind(ManaKind kind, float diameter, bool selected) =>
        Create(Palette.Of(kind.Color), diameter, carried: kind.IsCarried, selected: selected);

    /// <summary>印字コストの枠の玉。任意枠は灰色に星。</summary>
    public static ManaOrb ForSlot(CostSlot slot, float diameter)
    {
        var orb = Create(Palette.Of(slot), diameter);
        orb._isAnySlot = slot == CostSlot.Any;
        return orb;
    }

    /// <summary>袋の色ごとの行の玉。引き済みは中抜き。</summary>
    public static ManaOrb ForBag(ManaColor color, float diameter, bool drawn)
    {
        var orb = Create(Palette.Of(color), diameter);
        orb._isGhost = drawn;
        return orb;
    }

    /// <summary>
    /// 使用済みの実マナの玉（支払いに使ったもの）。中抜きで、持ち越し分なら角型枠を残す。
    /// 見た目は袋の引き済みと同じ中抜きだが意味が違うので、指したときの表示名は「使用済み」にする。
    /// </summary>
    public static ManaOrb ForUsed(Mana mana, float diameter)
    {
        var orb = Create(Palette.Of(mana.Color), diameter, carried: mana.IsCarried);
        orb._isGhost = true;
        orb.TooltipText = "使用済み";
        orb.MouseFilter = MouseFilterEnum.Pass;
        return orb;
    }

    /// <summary>敵の公開順列の玉。生成済みなので減光せず、次回の抽選で引く個体（<paramref name="isNext"/>）だけ金枠で強調する。</summary>
    public static ManaOrb ForUpcoming(ManaColor color, float diameter, bool isNext)
    {
        var orb = Create(Palette.Of(color), diameter, selected: isNext);
        orb._isNext = isNext;
        orb.TooltipText = isNext ? "次回の抽選で引く" : "抽選順";
        orb.MouseFilter = MouseFilterEnum.Pass;
        return orb;
    }

    /// <summary>
    /// 敵の公開順列の未生成の末尾（予約袋がまだ生成されていない部分）。
    /// 次回の抽選で引く枠に入る分（<paramref name="isNext"/>）は、既知の個体と同じ金枠で強調する（「？」は維持）。
    /// </summary>
    public static ManaOrb Undetermined(float diameter, bool isNext = false)
    {
        var orb = Create(Palette.Muted, diameter, selected: isNext);
        orb._isUndetermined = true;
        orb._isNext = isNext;
        orb.TooltipText = isNext ? "未定（次回の抽選で引く。予約袋はまだ生成されていない）" : "未定（予約袋はまだ生成されていない）";
        orb.MouseFilter = MouseFilterEnum.Pass;
        return orb;
    }

    /// <summary>空いている枠（プールの空き）。</summary>
    public static ManaOrb EmptySlot(float diameter, bool carriedFrame)
    {
        var orb = Create(Palette.Muted, diameter, carried: carriedFrame);
        orb._isEmpty = true;
        return orb;
    }

    private static ManaOrb Create(Color fill, float diameter, bool carried = false, bool selected = false)
    {
        var orb = new ManaOrb { _fill = fill, _diameter = diameter, _isCarried = carried, _isSelected = selected };
        var size = diameter + (carried ? FramePadding * 2 : 0) + (selected ? 4 : 0);
        orb.CustomMinimumSize = new Vector2(size, size);
        return orb;
    }

    public override void _Draw()
    {
        var center = Size / 2;
        var radius = _diameter / 2;
        if (_isCarried)
        {
            var half = radius + FramePadding;
            var frame = new Rect2(center - new Vector2(half, half), new Vector2(half * 2, half * 2));
            DrawRect(frame, new Color("#27323f"));
            DrawRect(frame, new Color("#8194a8"), filled: false, width: 1f);
        }

        if (_isUndetermined)
        {
            DrawArc(center, radius - 1, 0, Mathf.Tau, 32, _fill with { A = 0.45f }, 1f, antialiased: true);
            var font = ThemeDB.FallbackFont;
            var fontSize = Mathf.RoundToInt(_diameter * 0.8f);
            DrawString(font, center + new Vector2(-_diameter * 0.2f, fontSize * 0.33f), "?", HorizontalAlignment.Left, -1, fontSize, _fill with { A = 0.8f });
        }
        else if (_isEmpty)
        {
            DrawArc(center, radius - 1, 0, Mathf.Tau, 32, _fill with { A = 0.7f }, 1f, antialiased: true);
        }
        else if (_isGhost)
        {
            DrawArc(center, radius - 1, 0, Mathf.Tau, 32, _fill with { A = 0.55f }, 2f, antialiased: true);
        }
        else
        {
            DrawCircle(center, radius, _fill);
            DrawArc(center, radius, 0, Mathf.Tau, 32, new Color(1, 1, 1, 0.22f), 1f, antialiased: true);
        }

        if (_isAnySlot)
        {
            DrawStar(center, radius * 0.6f, new Color("#e5e5e5"));
        }

        if (_isSelected)
        {
            DrawArc(center, radius + 2.5f, 0, Mathf.Tau, 40, Palette.GoldLight, 2f, antialiased: true);
            // チェックは右下の外側に置き、色・持越の識別を隠さない。
            if (_isNext)
            {
                return;
            }

            var check = center + new Vector2(radius * 0.75f, radius * 0.75f);
            DrawCircle(check, 6f, new Color("#e6ce91"));
            DrawPolyline([check + new Vector2(-3, 0), check + new Vector2(-1, 2.5f), check + new Vector2(3, -2.5f)], new Color("#1b2430"), 1.6f, antialiased: true);
        }
    }

    private void DrawStar(Vector2 center, float size, Color color)
    {
        var inner = size * 0.35f;
        var points = new Vector2[8];
        for (var i = 0; i < 8; i++)
        {
            var angle = Mathf.Pi / 4 * i - Mathf.Pi / 2;
            var length = i % 2 == 0 ? size : inner;
            points[i] = center + new Vector2(Mathf.Cos(angle), Mathf.Sin(angle)) * length;
        }

        DrawColoredPolygon(points, color);
    }
}
