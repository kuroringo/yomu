<div align="center">
<img src="docs/icon.png" alt="" width="112">

# Yomu（読む）

Markdown を読むだけの、Mac 用アプリ

日本語 · English · 한국어 · 繁體中文
</div>

![Yomu で Markdown の文書を開いたところ。囲み、図、数式、表、コードが表示されている](docs/screenshot.png)

*English: Yomu ("to read") is a read-only Markdown viewer for macOS, tuned for Japanese text. Since I started working with AI, more and more of what I read and write is Markdown. I looked for a simple viewer just for reading, but most came with editing, exporting and more, and I did not find the bare minimum I was after. So I made Yomu, aiming for a tool as simple as Vim or Ghostty: one text file for settings, and nothing on screen but the text. It cares about three things: reading in the font and colors you like, reopening the same window where you left off, and refreshing when the file changes. Math and Mermaid diagrams work offline. There is no editor; Shift-Return hands the file to yours. The settings file uses Ghostty's syntax, key names and themes. The interface is in English, Japanese, Korean or Traditional Chinese, following your Mac. [MIT License](LICENSE).*

*한국어: Yomu는 Markdown 문서를 읽기만 하는 간결한 macOS용 앱입니다. 화면이 한국어로 표시됩니다.*

*繁體中文：Yomu 是只用來閱讀 Markdown 的 macOS App，簡單輕巧，介面支援繁體中文。*

## 作った理由

AI を使うようになって、Markdown で文章をやり取りすることが増えました。
そこで、読むことだけに絞ったシンプルなビュアーを探しました。
けれども多くは編集や書き出しまで備えた多機能なもので、求めている必要最小限のものは見つかりませんでした。
そのために作ったのが Yomu です。

目指したのは、Vim や Ghostty と同じくらいシンプルな道具です。
設定はテキストファイル一つで済み、画面には読む文章だけがあります。
大切にしているのは、次の三つだけです。

- 好みの書体と配色で読める
- 前回と同じウインドウで、読みかけの場所から開く
- ファイルが書き換えられたら、表示も新しくなる

編集も、書き出しも、フォルダ一覧もありません。
`.md` を開いて、読んで、閉じる。それだけのアプリです。

## できること

- Markdown（GitHub 形式）を表示する。表、チェックリスト、脚注、色付きの囲み（`> [!NOTE]` など）、コードの色分け、手元の画像と SVG に対応
- 数式（`$…$`、`$$…$$`、`\(…\)`、`\[…\]`）と Mermaid の図を表示する。通信はせず、文書にあるときだけ部品を読み込む
- 前回の大きさ・位置・最大化・全画面のまま開く
- ファイルごとに、前回読んでいた位置から開く
- ファイルが保存されたら、読んでいる位置を保ったまま表示を更新する
- 画面の言語は、日本語、英語、韓国語、繁体字中国語から Mac の設定に合わせて選ばれる
- 日本語の文書を自然に組む。禁則処理のほか、文の途中の改行で空白が入らない、`**「強調」**` が正しく太字になる、など

| 操作 | 動き |
|---|---|
| ⌘O | 開く（ウインドウへのドロップでも開く） |
| ⌘F、⌘G、⇧⌘G | 検索、次へ、前へ |
| ⌘+、⌘-、⌘0 | 文字を大きく、小さく、元に戻す |
| ⌘, | 設定ファイルを開く |
| ⇧Return | 読んでいる文書をエディタで開く（設定で `editor` を指定したときだけ） |
| q、⌘Q | 終了する（検索欄では、q は文字として入る） |

二つ目以降のファイルはタブで開きます。

直したいところを見つけたら、⇧Return でエディタに移れます。MacVim なら、読んでいる行から始まります。保存すると、Yomu の表示も同じ位置のまま新しくなります。

書き方の基準は GitHub です。Obsidian 独自の書き方（`[[リンク]]` など）には対応していません。

## 入れ方

1. [Releases](https://github.com/kuroringo/yomu/releases) から zip をダウンロードして展開し、`Yomu.app` を「アプリケーション」フォルダに入れます。
2. `.md` ファイルをウインドウにドロップするか、⌘O で開きます。

macOS 15 以降で動くように作っています。Apple Silicon と Intel の両方に対応します。ただし、動作を確かめたのは macOS 27 の Apple Silicon だけです。

`.md` をいつも Yomu で開くには、Finder で `.md` を選んで ⌘I を押し、「このアプリケーションで開く」で Yomu を選んで「すべてを変更」を押します。

## 設定

設定は `~/.config/yomu/config` にまとめます。書き方と項目名は [Ghostty](https://ghostty.org) に合わせてあり、保存するとすぐ反映されます。間違いがあれば、画面の右下に行番号つきで出ます。

```
font-family = UDEV Gothic NF
font-size = 20
adjust-cell-height = 20%
theme = Iceberg Dark
```

| 項目 | 初期値 | 意味 |
|---|---|---|
| `font-family` | システムの書体 | 複数行書くと、上から順に使えるものを使う |
| `font-family-code` | `font-family` と同じ | コードの書体 |
| `font-size` | `18` | 文字の大きさ |
| `font-thicken` | `false` | 文字を少し太らせる |
| `adjust-cell-height` | `40%` | 行の高さ。書体本来の高さに足す割合 |
| `content-width` | `840` | 本文の幅 |
| `theme` | `light:Iceberg Light,dark:Iceberg Dark` | 配色。一つだけ書くと、いつもその配色になる |
| `background`、`foreground`、`palette` など | テーマの色 | テーマの色を一部だけ変える |
| `window-save-state` | `always` | `always` は前回の状態で、`never` は下の3行の指定で開く |
| `window-width`、`window-height` | なし | 開くときの大きさ。単位はポイント（Ghostty は文字数） |
| `maximize` | `false` | 最大化して開く |
| `fullscreen` | `false` | 全画面で開く |
| `remote-images` | `false` | Web 上の画像を読み込む |
| `editor` | なし | ⇧Return で開くエディタの名前。例: `MacVim`。指定しなければ、⇧Return を押しても何も起きない |

配色は、Ghostty のテーマファイルをそのまま読みます。次の順に探します。

1. `~/.config/yomu/themes/`
2. `~/.config/ghostty/themes/`
3. Yomu に入っているもの（Iceberg Dark と Iceberg Light）
4. `/Applications/Ghostty.app` に入っているもの

Ghostty が入っていなくても使えます。

## 安全のために

Yomu は、開いた文書を信用しない前提で扱います。

- 文書に含まれる HTML は無害化し、スクリプトは動かしません。文書が独自に見た目を変えることもできません。
- Web 上の画像は、初期設定では読み込みません。画像の URL を通じて、開いたことや文書の中身が外に伝わるのを防ぐためです。
- 文書のリンクから手元のファイルを実行することはありません。文書以外は Finder で場所を示すだけです。
- 利用状況の送信や、更新の確認のための通信はしません。

## 開発

| 場所 | 役割 |
|---|---|
| `Sources/Yomu/` | アプリ本体（AppKit、WKWebView） |
| `Resources/*.lproj/`、`web/words.js` | 画面の文言の翻訳（日本語、韓国語、繁体字中国語）と、設定ファイルのひな形。英語の文言は Swift のコードにある |
| `Sources/YomuCore/` | 設定・配色・ウインドウ配置の計算。画面に依存せず、テストがある |
| `web/markdown.js` | Markdown から HTML への変換 |
| `web/main.js` | 表示側。無害化、読書位置、リンク、検索 |
| `web/math-syntax.js`、`web/math.js`、`web/diagram.js` | 数式の見分けと描画（KaTeX）、図の描画（Mermaid） |
| `Resources/web/` | HTML と CSS。`.js`、`katex.css`、`fonts/` は `web/` からの生成物なので、直接は直さない |

自分でビルドするには、Xcode が要ります。

```sh
git clone https://github.com/kuroringo/yomu.git
cd yomu
scripts/build.sh --install     # ビルドして /Applications に入れる
```

```sh
scripts/build.sh               # テスト、ビルド、署名 → build/Yomu.app
swift scripts/make-icon.swift  # アイコンを描き直す
TEAM_ID=… scripts/release.sh   # 配布版を作り、Apple の公証を受ける（Apple Developer Program のチーム ID が要る）
```

`web/` を直すときだけ Node.js が要ります。最初に `web/` で `npm ci --ignore-scripts` を実行しておくと、`scripts/build.sh` が作り直します。署名には、キーチェーンにある Developer ID を使います。なければ、その Mac だけで動く簡易な署名になります。

不具合の報告は歓迎します。一方で、「余分な機能がないこと」が Yomu の仕様なので、機能の追加はほとんどお受けできません。

## 応援

Yomu は無料で、機能の制限もありません。気に入ったら、[GitHub Sponsors](https://github.com/sponsors/kuroringo) から応援していただけるとうれしいです。

## ライセンス

[MIT License](LICENSE)。同梱しているほかの方のソフトウェアと配色の著作権表示は、[THIRD-PARTY-NOTICES.txt](Resources/THIRD-PARTY-NOTICES.txt) にあります。
