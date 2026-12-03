# docs/agents — 役割別のエージェント

> **目的**: issue を「計画 → 調査・判断 → 設計 → 実装 → テスト」と進めるときに、工程ごとに役割を分けたエージェント（サブエージェント）を呼ぶための決まり。役割の中身の**正本はこのフォルダ**に置き、ツールごとのファイル（`.claude/agents/`・`.github/agents/`）はここを読むよう指すだけにする。
> **いつ読むか**: issue を1件進め始めるとき（メインのエージェント）。役割として呼ばれたとき（その役割のファイルだけ）。
> **差し替え**: そのまま使える。役割を足す（例: programmer・tester・qa）ときは §6。役割を使わないプロジェクトは、このフォルダと `.claude/agents/`・`.github/agents/` を消し、`AGENTS.md` §0 の表の行も消す。

---

## 1. 役割の一覧

| 役割 | やること | モデルの目安 | 正本 |
|---|---|---|---|
| planner | issue を読み、作業を分ける。完了条件の不足・あいまい・要調査の点を洗い出し、investigator・judge に渡す点を決める | 中〜高（Sonnet〜Opus） | [planner.md](planner.md) |
| investigator | 調べればわかる点を調べて要約する（コード・文書・外部の情報） | 低（Haiku） | [investigator.md](investigator.md) |
| judge | 決めきれない点を判断する。人が見ているときは選択肢とおすすめを出して聞く。無人実行では仮決めして Q 番号つきの未決定事項に残す | 高（Opus） | [judge.md](judge.md) |
| designer | 作業ごとの設計を issue の `## 設計` コメントに書き、システムの設計書（`docs/spec/`）の直す箇所を決める | 中（Sonnet） | [designer.md](designer.md) |
| reviewer | 工程ごとの成果物をレビューし、指摘を種類ごとの戻し先に返す | **高（Opus）に固定**（工程ごとに毎回見るので、見落としを減らす） | [reviewer.md](reviewer.md) |

- **実装・テストは、programmer・tester の役割ができるまでメインのエージェント**（セッション本体・定期タスク本体）が行う
- モデルは目安。ツールで指定できるときだけ指定する（Claude Code は `.claude/agents/` の `model`）。指定できないツールでは、呼ぶ側が目安に合わせて選ぶ（仮決め: #17 Q2）
- planner は Claude Code では `sonnet` を指定している。issue が大きい・要件があいまいなときは、呼ぶ側が Opus に上げてよい（仮決め: #17 Q3）

## 2. フロー

```mermaid
flowchart TD
  I[issue] --> P[planner: 分解・不足の洗い出し]
  P -->|調べる点があれば| V[investigator]
  P -->|決める点があれば| J[judge]
  V --> D
  J --> D
  P --> D[designer: issue の ## 設計 / docs/spec の直す箇所]
  D --> R1{reviewer: 設計}
  R1 -->|OK| M[メイン: 実装]
  M --> R2{reviewer: 実装}
  R2 -->|OK| T[メイン: テスト]
  T --> R3{reviewer: テスト}
  R3 -->|OK| PR[PR を Ready for review]
  R1 -.->|指摘| B[戻し先 §3]
  R2 -.->|指摘| B
  R3 -.->|指摘| B
```

- **呼ぶ役割**: planner・designer・reviewer は**毎回**。investigator・judge は、planner が「調べる点」「決める点」を出したときだけ呼ぶ（小さな issue では呼ばない）
- **レビューの時点**: 設計・実装・テストの**工程ごとに毎回** reviewer が見る
- 呼び出しはメインのエージェントが行う。役割どうしが直接呼び合わない（受け渡しは issue のコメントを通す。§4）

### タスク分解（sub-issue にする条件）

- 普段は**元の issue の中のチェックリスト**（planner の `## 計画`）で済ませる
- **1 PR で終わらない大きさ**なら sub-issue に分け、それぞれに `claude-auto`・優先度・`## 依存` を付けてキューに積む（[AI_UNATTENDED §4](../AI_UNATTENDED.md) の依存のルールに沿う）。元の issue には sub-issue の一覧を書く
- 「1 PR で終わらない大きさ」の目安（仮決め: #17 Q6）: 差分が [AI_WORKFLOW §3](../AI_WORKFLOW.md) の目安（`{{MAX_DIFF_LINES}}` 行）を超えそう、**または**受け入れ条件が独立に3つ以上あり、それぞれ単独で動かせる（マージしても壊れない）

## 3. 指摘の戻し先と繰り返しの上限

reviewer の指摘は、誤りの種類で戻し先を振り分ける。

| 誤りの種類 | 戻し先 |
|---|---|
| 要件・issue の読み違い | planner |
| 判断が割れる・決めた内容がおかしい | judge |
| 設計の誤り | designer |
| 実装・テストの誤り | メイン（将来は programmer・tester） |

- **繰り返しの上限**: 工程ごとに、指摘 → 修正を **2回まで**。2回で収まらない指摘は、PR 本文の「確認してほしい点」に回して先へ進む（止まらない）
- 戻し先が前の工程（例: 実装のレビューで設計の誤り）のときは、その役割が直したあと、直した工程から reviewer が見直す。回数は指摘が出た工程（この例では実装）に数える

## 4. 受け渡しの書式と作業物の置き場所

作業物は原則 **issue のコメント**に置く（[AI_DESIGN §1](../AI_DESIGN.md)。作業ごとの設計を issue に置くのと同じ考え方）。`docs/` には清書（`docs/spec/` などの成果物）だけを残す。

| 役割 | issue のコメントの見出し | 中身 |
|---|---|---|
| planner | `## 計画` | 作業のチェックリスト・調べる点・決める点・sub-issue にするか |
| investigator | `## 調査` | 調べる点ごとの答え・根拠（ファイルの場所・URL）・わからなかったこと |
| judge | `## 判断` | 決める点ごとの選択肢・おすすめ（無人実行では仮決め）と理由。未決定事項は `## 設計` にも写す |
| designer | `## 設計` | [AI_DESIGN §2](../AI_DESIGN.md) のテンプレート |
| reviewer | `## レビュー: 設計`・`## レビュー: 実装`・`## レビュー: テスト` | 指摘の表（[reviewer.md](reviewer.md) §出力）と回数 |

- **見出しごとにコメントを1つだけ作り、直すときはそのコメントを編集する**（新しいコメントを増やさない。issue の元の本文は書き換えない）（仮決め: #17 Q4）
- 実装・テストのレビューの指摘は、PR のレビューのコメントにも書いてよい。正本は issue の `## レビュー: …`
- ファイルでしか置けない大きな作業物（長い調査の表・試しに作ったデータなど）だけ、`.github/docs/work/issue-<番号>/` に置く。成果物として求められていないものは、**PR のマージ前に消す**（仮決め: #17 Q7）

## 5. ツールごとの置き場所

正本は `docs/agents/<役割>.md`。ツールごとのファイルは、frontmatter（ツールが読む設定）と「正本を読んで従う」の1文だけを持つ。**中身をツールごとに書き分けない。**

| ツール | 置き場所 | 形式（公式の文書） |
|---|---|---|
| Claude Code | `.claude/agents/<役割>.md` | サブエージェント。frontmatter の `name`・`description`・`tools`・`model`（[Subagents](https://code.claude.com/docs/en/sub-agents)） |
| GitHub Copilot（github.com・VS Code・CLI） | `.github/agents/<役割>.agent.md` | カスタムエージェント。frontmatter の `name`・`description`（[Custom agents configuration](https://docs.github.com/en/copilot/reference/custom-agents-configuration)）。`model` は環境でモデル名が違うので書かない（仮決め: #17 Q2） |
| Cursor・Cline・Roo Code・Gemini CLI など | （専用のファイルは置かない） | `AGENTS.md` §0 の表から `docs/agents/` を読み、メインのエージェントが役割の手順を順に行う |

- 書式は変わることがある。足す・直すときは、上の公式の文書で最新の形を確かめる

## 6. 役割を足す・直す

1. `docs/agents/<役割>.md` を、既存の役割と同じ見出し（やること・入力・出力・やらないこと・モデルの目安・手順）で作る
2. `.claude/agents/<役割>.md` と `.github/agents/<役割>.agent.md` を、既存のファイルをコピーして名前と `description` だけ変える
3. §1 の表・§2 の図・§3 の戻し先を直す。`README.md` の構成も直す
