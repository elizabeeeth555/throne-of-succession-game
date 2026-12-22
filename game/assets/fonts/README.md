# フォント

`NotoSansJP-Subset.ttf`：Noto Sans JP（SIL Open Font License 1.1、`OFL.txt`）のRegular（wght=400）を、サブセット化した静的フォント。取得元は google/fonts の `ofl/notosansjp/NotoSansJP[wght].ttf`。

収録文字：ASCII、JIS X 0208（かな・記号・第1/第2水準漢字）、およびリポジトリ内のテキスト（`game/`の`.gd`・`.tscn`・`.tres`・`.json`など）に出る非ASCII文字。
新しい文字（JIS X 0208外の漢字など）を使うと豆腐になるので、フォントを作り直す（`pyftsubset`相当で文字を足す）。
