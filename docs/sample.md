# 読むための道具

Yomu は、Markdown を**読むだけ**のアプリです。書くのは使い慣れた Vim や VS Code に任せ、`README.md` やメモ、AI が書いた長い文書を、落ち着いて読める形で表示します。

> [!TIP]
> ファイルが書き換えられると、読んでいる位置を保ったまま表示も新しくなります。

```mermaid
flowchart LR
  A[書く] --> B[保存する] --> C[読む]
  C -- 直したいとき --> A
```

平均は $\bar{x} = \frac{1}{n} \sum_{i=1}^{n} x_i$ のように、文の中にも式を書けます。

| 項目 | 例 | 意味 |
|---|---|---|
| `theme` | `Iceberg Dark` | 配色 |
| `font-size` | `20` | 文字の大きさ |

```swift
// ほかの文書へのリンクはタブで開く
func open(_ url: URL) -> Bool { tabs.append(url); return true }
```

## 使い始めるとき

- [x] 書体と配色を選ぶ
- [ ] `.md` を開くアプリに指定する

## そのほかの書き方

![書いて保存すると Yomu の表示が更新される](figure.svg)

$$
\int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
$$

> 機能を足す前に、本当に要るかを疑う。

<details><summary>折りたたみ</summary>

<kbd>⌘</kbd> <kbd>F</kbd> で検索、<mark>印</mark>、脚注[^1]。

</details>

[^1]: 脚注は文書の最後にまとまります。
