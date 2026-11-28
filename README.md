# batch-download-videos

TSV に並べた動画の URL を、yt-dlp で順にダウンロードする PowerShell スクリプト。

yt-dlp だけでも URL の一括ダウンロードはできるが、このスクリプトでは次のことができる。

- TSV に書いたグループとタイトルで、保存先のフォルダとファイル名を決める
- 番号の範囲を指定して一部だけダウンロードする
- 保存済みの動画を飛ばし、失敗した動画を一覧に残す
- 1本ごとに待ち時間を入れる

※ ダウンロードしてよい動画だけに使うこと。サイトの利用規約や著作権に注意する。

## ファイル構成

| ファイル | 内容 |
|---|---|
| `src/batch-download-videos.ps1` | 一括ダウンロードスクリプト |
| `examples/video-list.tsv` | 動画リストのサンプル |

## 必要なもの（Windows）

```powershell
winget install yt-dlp.yt-dlp
```

```powershell
winget install Gyan.FFmpeg
```

インストール後、新しい PowerShell を開いて `yt-dlp --version` が通ることを確認する。

スクリプトは Windows PowerShell 5.1 と PowerShell 7 のどちらでも動く。

## 動画リスト（TSV）

TSV は UTF-8・タブ区切りで、1行目は見出し行（スクリプトは内容を見ずに読み飛ばす）。

```
num	group	url	title
1	part-1	https://example.com/videos/intro	Introduction
2	part-1	https://example.com/videos/basics	Basics 1
3	part-2	https://example.com/videos/advanced	Advanced Topics
```

| 列 | 内容 | スクリプトでの使われ方 |
|---|---|---|
| `num` | 整数の番号 | ファイル名の頭に3桁のゼロ埋めで付く（`001-`、1000以上は4桁）。`-From` / `-To` の範囲指定に使う |
| `group` | グループ名 | 保存先のサブフォルダ名になる |
| `url` | 動画の URL | そのまま yt-dlp に渡す。yt-dlp が対応しているサイトの URL ならよい |
| `title` | タイトル | ファイル名に使う。スペースとファイル名に使えない文字はハイフンに置き換える。サイト側の動画タイトルは使わない |

- `num` が数字でない行は、エラーが表示されてその行だけ飛ばされる（`failed.txt` には出ない）
- `num` が重複していても動くが、`group` と `title` も同じだとファイル名がぶつかり、後の動画は保存されない（`--no-overwrites` のため）

## 使い方

```powershell
powershell -ExecutionPolicy Bypass -File .\src\batch-download-videos.ps1 -VideoList .\video-list.tsv -OutDir .\output-videos
```

範囲を指定して実行する例:

```powershell
powershell -ExecutionPolicy Bypass -File .\src\batch-download-videos.ps1 -VideoList .\video-list.tsv -OutDir .\output-videos -From 1 -To 100
```

ドメイン制限のある埋め込み動画（特定のサイトに埋め込んだときだけ再生できる動画）は、`-Referer` に埋め込み元のサイトを指定する:

```powershell
powershell -ExecutionPolicy Bypass -File .\src\batch-download-videos.ps1 -VideoList .\video-list.tsv -OutDir .\output-videos -Referer "https://example.com/"
```

相対パスは、実行したフォルダから見た場所になる。

### オプション

| オプション | 既定値 | 内容 |
|---|---|---|
| `-VideoList` | なし（必須） | 動画リスト（TSV）の場所 |
| `-OutDir` | なし（必須） | 保存先フォルダ |
| `-Referer` | なし | yt-dlp に渡す referer。ドメイン制限のある動画で必要 |
| `-From` | `1` | ダウンロードする範囲の開始（TSV の `num` 列の番号） |
| `-To` | `9999` | ダウンロードする範囲の終了（TSV の `num` 列の番号） |
| `-WaitSeconds` | `3` | 1本ごとの待ち時間（秒） |

yt-dlp には次のオプションを常に付けている。

- `--download-archive <OutDir>\downloaded.txt`
- `--no-overwrites --windows-filenames`
- `--retries 10 --fragment-retries 10`

## 出力

```
<OutDir>\
  downloaded.txt          保存済み動画の記録（yt-dlp の --download-archive）
  failed.txt              失敗した動画の一覧（失敗があったときだけ作られる）
  <group>\
    <num>-<title>.mp4
```

- ファイル名は `<num を3桁にしたもの>-<title>.<拡張子>`。拡張子は yt-dlp が決める
- `failed.txt` の中身は `num / url / title` のタブ区切り（見出し行なし）
- `downloaded.txt` と `failed.txt` は、スクリプトのフォルダではなく **`<OutDir>` の中** にできる

## 再実行とエラー対処

- 再実行しても問題ない。`downloaded.txt` に記録された動画は飛ばす。記録はサイト名と動画 ID（例: `vimeo 123456789`）なので、TSV の番号やタイトルを変えても取り直さない
- 失敗した動画は `failed.txt` に出る。もう一度スクリプトを実行すれば、未取得の分だけ再取得する
- **注意:** `failed.txt` は失敗があったときだけ上書きされる。再実行で全部成功しても前回の `failed.txt` は残るので、最後に `All done.` と出たかで判断する
- 403 や 429 のエラーが続く場合は、配信側の一時的な制限であることが多い。`-WaitSeconds` を長くするか、時間をおいて実行する

## できないこと

- ログインが必要なサイト（yt-dlp にクッキーを渡すオプションがない）
- DRM がかかった動画
- 動画ごとに違う referer を指定すること（1回の実行につき1つ。必要なら TSV を分けて実行する）

## 動画リストの扱い

URL のリストと referer があれば誰でも動画を取得できてしまう場合があるので、動画リストはリポジトリに入れない。`.gitignore` で `examples/` 以外の `*.tsv` と、ダウンロードした動画を除外している。

## ライセンス

[MIT License](LICENSE)
