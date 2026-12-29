# Yomu

Mac 専用の Markdown ビュアー。読むだけのアプリで、編集はしない。

「余分な機能がないこと」が仕様。機能を足す前に、本当に要るかを疑う。

## できること

- Markdown（GitHub 形式）の表示。表、チェックリスト、脚注、コードの色分け、手元の画像
- 前回の大きさ・位置・最大化・全画面で開く。ファイルごとに読んでいた位置から再開する
- ファイルが保存されたら表示を更新する
- 検索（⌘F、次 ⌘G、前 ⇧⌘G）、文字の大きさ（⌘+ ⌘- ⌘0）
- 二つ目以降のファイルはタブで開く

数式、Mermaid、書き出し、目次、フォルダ一覧はない。

## 設定

`~/.config/yomu/config`（⌘, で開く）。書式と項目名は Ghostty に合わせてあり、保存すると反映される。間違いは画面の右下に行番号つきで出る。項目の一覧は `Resources/config`。

- `theme` は Ghostty のテーマ名をそのまま使う。探す順は `~/.config/yomu/themes`、`~/.config/ghostty/themes`、アプリ内（Iceberg のみ）、Ghostty.app
- `adjust-cell-height` は Ghostty と同じく、書体本来の行の高さに足す割合
- `window-width` / `window-height` の単位はポイント（Ghostty は文字数）

## 作り

| 場所 | 役割 |
|---|---|
| `web/markdown.js` | Markdown から HTML への変換（markdown-it、highlight.js） |
| `web/main.js` | 画面側。無害化（DOMPurify）、読書位置、リンク、検索 |
| `Resources/web/` | HTML、CSS と、`web/` を束ねた `yomu.js`（生成物） |
| `Sources/YomuCore/` | 設定・配色・ウインドウ配置の計算。画面に依存せず、テストがある |
| `Sources/Yomu/` | アプリ本体（AppKit、WKWebView） |

文書は信用しない前提で扱う。HTML は無害化し、CSP でスクリプトと通信を止める。Web 上の画像は `remote-images = true` のときだけ読む。文書のリンクから手元のファイルを実行することはなく、文書以外は Finder で示すだけ。

## ビルド

```sh
scripts/build.sh            # テスト、ビルド、署名 → build/Yomu.app
scripts/build.sh --install  # /Applications にも入れる（Yomu は終了しておく）
swift scripts/make-icon.swift  # アイコンを描き直す
```
