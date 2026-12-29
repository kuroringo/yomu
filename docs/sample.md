---
title: 表示の見本
---

# 読むための道具

Yomu は、Markdown を**読むだけ**のアプリです。書くのは使い慣れた Vim や VS Code に任せ、`README.md` やメモ、AI が書いた長い文書を、落ち着いて読める形で表示します。

![書いて保存すると Yomu の表示が更新される](figure.svg)

## 覚えていること

- 前回の大きさと位置（最大化・全画面も）
- ファイルごとの読みかけの場所

## 使い始めるとき

- [x] 書体と配色を選ぶ
- [ ] `.md` を開くアプリに指定する

> 機能を足す前に、本当に要るかを疑う。

> [!TIP]
> `> [!TIP]` で始めると、色付きの囲みになります。

| 項目 | 例 | 意味 |
|---|---|---|
| `theme` | `Iceberg Dark` | 配色 |
| `font-size` | `20` | 文字の大きさ |

```swift
// ほかの文書へのリンクはタブで開く
func open(_ url: URL) -> Bool { tabs.append(url); return true }
```

数式も図も表示します。$E = mc^2$ のように文中にも書けます。

$$
\bar{x} = \frac{1}{n} \sum_{i=1}^{n} x_i
$$

```mermaid
flowchart LR
  A[書く] --> B[保存する] --> C[読む]
  C -- 直したいとき --> A
```

<details><summary>そのほかの書き方</summary>

<kbd>⌘</kbd> <kbd>F</kbd> で検索、<mark>印</mark>、脚注[^1]。

</details>

[^1]: 脚注は文書の最後にまとまります。
