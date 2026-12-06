using Godot;

namespace ThroneOfSuccession.Game.Media;

/// <summary>効果音と曲を鳴らす。素材が未設定なら何もしない（無音）。</summary>
public partial class SoundPlayer : Node
{
    private readonly AudioStreamPlayer _se = new();
    private readonly AudioStreamPlayer _bgm = new();

    public override void _Ready()
    {
        AddChild(_se);
        AddChild(_bgm);
    }

    public void PlaySe(string id)
    {
        if (AssetLibrary.Audio(id) is { } stream)
        {
            _se.Stream = stream;
            _se.Play();
        }
    }

    public void PlayBgm(string id)
    {
        if (AssetLibrary.Audio(id) is { } stream)
        {
            _bgm.Stream = stream;
            _bgm.Play();
        }
    }
}
