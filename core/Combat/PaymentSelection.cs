namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード・固有行動1回の支払いを、枠ごとに実マナの種類を1つずつ選んで決める状態（M4-UI-001）。
/// 選べるのは合法な支払い（<see cref="PaymentOptions"/>）にある種類だけで、選び終えたら合法な要求（<see cref="ToRequest"/>）になる。
/// 戦闘の状態は変えない。作った後に戦闘の状態が変わったら作り直す。
/// </summary>
public sealed class PaymentSelection
{
    private readonly IReadOnlyList<PaymentOption> _options;
    private readonly ManaKind?[] _selected;
    private readonly IReadOnlyList<ManaKind>[] _choices;

    /// <param name="playable">支払うカード・固有行動。</param>
    /// <param name="options">そのカード・固有行動の合法な支払い（<see cref="PaymentOptions.For"/> の結果）。</param>
    /// <exception cref="ArgumentException">支払いがない（使えない）、または支払いごとに枠の数が違う場合。</exception>
    public PaymentSelection(PlayableId playable, IReadOnlyList<PaymentOption> options)
    {
        ArgumentNullException.ThrowIfNull(options);
        if (options.Count == 0)
        {
            throw new ArgumentException("支払いがありません（使えないカード・固有行動です）。", nameof(options));
        }

        var slotCount = options[0].Kinds.Count;
        if (options.Any(o => o.Kinds.Count != slotCount || o.Payment.Count != slotCount))
        {
            throw new ArgumentException("支払いごとに枠の数が違います。", nameof(options));
        }

        Playable = playable;
        _options = options;
        _selected = new ManaKind?[slotCount];
        _choices = [.. Enumerable.Range(0, slotCount).Select(slot =>
            Array.AsReadOnly(options.Select(o => o.Kinds[slot]).Distinct().OrderBy(k => k.Color).ThenBy(k => k.IsCarried).ToArray()))];

        // 支払いが1通りなら全部の枠、複数でも種類が1つしかない枠は、選ぶ余地がないので選んでおく（M4-UI-001「実質1通りなら自動選択」）。
        for (var slot = 0; slot < slotCount; slot++)
        {
            if (_choices[slot].Count == 1)
            {
                _selected[slot] = _choices[slot][0];
            }
        }
    }

    /// <summary>支払うカード・固有行動。</summary>
    public PlayableId Playable { get; }

    /// <summary>枠の数（印字コストの枠の数）。</summary>
    public int SlotCount => _selected.Length;

    /// <summary>全部の枠を選び終えたか。選び終えるまで使えない（M4-UI-001「選択が揃うまで使用不可」）。</summary>
    public bool IsComplete => _selected.All(k => k is not null);

    /// <summary>枠に出す種類（色の順、同じ色なら当ターン抽選分・持ち越し分の順）。どれかの合法な支払いでその枠に払う種類をすべて含む。</summary>
    /// <exception cref="ArgumentOutOfRangeException">枠の番号が範囲外の場合。</exception>
    public IReadOnlyList<ManaKind> ChoicesFor(int slot)
    {
        ThrowIfOutOfRange(slot);
        return _choices[slot];
    }

    /// <summary>枠で選んでいる種類。選んでいなければ null。</summary>
    /// <exception cref="ArgumentOutOfRangeException">枠の番号が範囲外の場合。</exception>
    public ManaKind? SelectedKind(int slot)
    {
        ThrowIfOutOfRange(slot);
        return _selected[slot];
    }

    /// <summary>
    /// 枠の種類を選ぶ。選んだ結果、ほかの枠の選択とそろう支払いがなくなったら、そろわなくなった枠の選択を外す（左の枠から順に、残せるものは残す）。
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">枠の番号が範囲外の場合。</exception>
    /// <exception cref="ArgumentException">その枠に出していない種類の場合。</exception>
    public void Select(int slot, ManaKind kind)
    {
        ThrowIfOutOfRange(slot);
        if (!_choices[slot].Contains(kind))
        {
            throw new ArgumentException($"{slot + 1}枠目には {kind} を払えません。", nameof(kind));
        }

        _selected[slot] = kind;
        var kept = new ManaKind?[_selected.Length];
        kept[slot] = kind;
        for (var other = 0; other < _selected.Length; other++)
        {
            if (other == slot || _selected[other] is null)
            {
                continue;
            }

            kept[other] = _selected[other];
            if (!_options.Any(o => Matches(o, kept)))
            {
                kept[other] = null;
            }
        }

        kept.CopyTo(_selected, 0);
    }

    /// <summary>選んだ種類の支払いで、カード・固有行動を使う要求を作る。</summary>
    /// <exception cref="InvalidOperationException">選び終えていない場合。</exception>
    public PlayRequest ToRequest()
    {
        if (!IsComplete)
        {
            throw new InvalidOperationException("選んでいない枠があります。");
        }

        // 支払いは種類の並びで1つにまとめてあるので、全部の枠がそろう支払いは1つだけ。
        var option = _options.Single(o => Matches(o, _selected));
        return new PlayRequest(Playable, option.Payment);
    }

    /// <summary>選んである枠がすべて、この支払いの種類と一致するか（選んでいない枠は問わない）。</summary>
    private static bool Matches(PaymentOption option, ManaKind?[] selected) =>
        selected.Select((kind, slot) => kind is null || kind == option.Kinds[slot]).All(match => match);

    private void ThrowIfOutOfRange(int slot)
    {
        if (slot < 0 || slot >= _selected.Length)
        {
            throw new ArgumentOutOfRangeException(nameof(slot), slot, $"枠は0〜{_selected.Length - 1}です。");
        }
    }
}
