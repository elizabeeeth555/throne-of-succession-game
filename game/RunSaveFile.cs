using System.Text;
using Godot;

namespace ThroneOfSuccession.Game;

/// <summary>
/// ランの保存データのファイル（端末内1枠、user:// の下。M4-RUN-004）。何をいつ保存するかは core（<see cref="Core.Run.RunSave"/>）が決め、ここは読み書きだけを行う。
/// </summary>
internal static class RunSaveFile
{
    private const string FileName = "user://run.save";

    private static string FilePath => ProjectSettings.GlobalizePath(FileName);

    /// <summary>
    /// 書き込む。書きかけで落ちても前の保存データが壊れないよう、同じフォルダの一時ファイルに書いてディスクへ確実に出してから、置き換えの名前変更で差し替える。
    /// </summary>
    /// <exception cref="IOException">書き込めない場合。</exception>
    /// <exception cref="UnauthorizedAccessException">書き込む権限がない場合。</exception>
    public static void Write(string text)
    {
        var path = FilePath;
        var temporary = path + ".tmp";
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        using (var stream = new FileStream(temporary, FileMode.Create, System.IO.FileAccess.Write, FileShare.None))
        {
            var bytes = Encoding.UTF8.GetBytes(text);
            stream.Write(bytes);
            stream.Flush(flushToDisk: true);
        }

        File.Move(temporary, path, overwrite: true);
    }

    /// <summary>読む。保存データがなければ null。</summary>
    /// <exception cref="IOException">読めない場合。</exception>
    /// <exception cref="UnauthorizedAccessException">読む権限がない場合。</exception>
    public static string? Read()
    {
        var path = FilePath;
        return File.Exists(path) ? File.ReadAllText(path, Encoding.UTF8) : null;
    }

    /// <summary>削除する。保存データがなければ何もしない。</summary>
    /// <exception cref="IOException">削除できない場合。</exception>
    /// <exception cref="UnauthorizedAccessException">削除する権限がない場合。</exception>
    public static void Delete()
    {
        File.Delete(FilePath);
        File.Delete(FilePath + ".tmp");
    }
}
