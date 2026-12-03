# TROUBLESHOOTING — 困ったときの手順書

> **目的**: エラーや想定外の動きが起きたときに、**症状 → 考えられる原因 → 見る場所・対処**を引けるようにする。人が困ったときにも、後から来た AI が不具合を調べるときにも、まずここを見る。
> **いつ読むか**: エラー・想定外の動きに出会ったとき。**いつ書くか**: 画面のメッセージ・API のエラー（ステータス）・起動のログを足す・変えるとき（同じ PR で直す）と、困ったことの原因が分かったとき。
> **差し替え**: 節（起動・画面・API など）はプロジェクトの作りに合わせて足す・消す。`{{...}}` を埋める。末尾の「記載例」は消してよい。
> **書き方のコツ**: 1行 = 1つの症状。「見る場所」には、そのメッセージや判定を書いているファイルを書く（コードを探す手間を省く）。

---

## まず見る場所

どの症状でも、最初にここを見ると、どこで起きているかの見当が付く。

| 見る場所 | 何が分かるか |
|---|---|
| {{FIRST_LOOK_1}}（例: 開発サーバーを動かしているターミナル） | |
| {{FIRST_LOOK_2}}（例: ブラウザの開発者ツールの「コンソール」「ネットワーク」） | |
| `tools/errnav/bin/errnav show latest` | ログの中のいちばん新しいエラーと、発生箇所のソース（[tools/errnav](../tools/errnav/README.md)） |

## 起動

| 症状 | 考えられる原因 | 見る場所・対処 |
|---|---|---|
| {{SYMPTOM}} | | |

## 画面に出るメッセージ

| メッセージ | 考えられる原因 | 見る場所・対処 |
|---|---|---|
| {{MESSAGE}} | | |

## API のステータス

| ステータス・エラー | 考えられる原因 | 見る場所・対処 |
|---|---|---|
| {{STATUS}} | | |

## データ（記録がおかしい・消えた）

| 症状 | 考えられる原因 | 見る場所・対処 |
|---|---|---|
| {{DATA_SYMPTOM}} | | |

## テスト・CI

| 症状 | 考えられる原因 | 見る場所・対処 |
|---|---|---|
| {{CI_SYMPTOM}} | | |
| `setup-repo.sh` が「Private・GitHub 無料プランのため、ルールセット（既定ブランチの保護）を飛ばした」と警告する | GitHub の無料プランでは、Private リポジトリでルールセットが使えない | 想定どおり（ほかの設定は済んでいる）。代わりの守りは `docs/AI_GIT_WORKFLOW.md` §8「Private・無料プランのとき」 |
| `setup-repo.sh` が「ルールセットの設定に失敗しました」で止まる | Public なのに 403（管理者でないアカウントでログインしている・Codespaces の GITHUB_TOKEN を使っている）・GitHub の障害 | `gh auth status` でアカウントを見る。Codespaces なら `--codespace` を付ける。`scripts/github/setup-repo.sh` の `ruleset_api` |
| PR の画面に「Enable auto-merge」が出ない | Private・無料プランでは自動マージが使えない。または `setup-repo.sh` をまだ流していない | CI が通ってから手でスカッシュでマージする（`docs/AI_GIT_WORKFLOW.md` §8） |
| `labels` ワークフローの `actions/checkout` が `Repository not found` で失敗し、ラベルが同期されない（Private リポジトリ） | workflow の `permissions` に `contents: read` が無い（`permissions` を書くと、書いていない権限は無しになる） | `.github/workflows/labels.yml` の `permissions` に `contents: read` を足す（このテンプレートは足し済み） |

## 起きたことの記録

<!-- 実際に困ったことを、新しい順に1件ずつ足す。原因が分かったら、上の表にも足す -->

| 日付 | 起きたこと | 原因 | どうしたか |
|---|---|---|---|
| {{DATE}} | | | |

---

## 記載例

<details>
<summary>例: 経費精算アプリ（React + Express + SQLite）</summary>

```markdown
## まず見る場所
| `npm run dev` のターミナル | `[backend]` の行に backend の例外（500 のときは中身がここに出る） |
| 開発者ツールの「ネットワーク」で `/api/...` の行 | ステータス（400・404・500）と、応答の本文（`error`・`fieldErrors`） |

## 起動
| `ポート 3000 はほかのプログラムが使っています` と出て backend が終わる | 前に起動した backend が残っている | `lsof -i :3000` で探して止める。`backend/src/server.ts` |

## 画面に出るメッセージ
| サーバーに接続できません。backend が起動しているか確かめてください | backend が止まっている（Vite の proxy が 502 を返す） | ターミナルの `[backend]` を見る。文は `frontend/src/api-client.ts` |
| 入力に誤りがあります（＋欄の下に赤い文） | API の受け口のバリデーションで弾かれた（400） | 判定は `backend/src/validation/` |

## データ
| 追加の移動が消えた | 日次記録を消すと、追加の移動も一緒に消える（ON DELETE CASCADE） | 仕様どおり。`backend/src/db/migrations.ts` |

## 起きたことの記録
| 2026-11-04 | 画面が「エラーが起きました（HTTP 502）」だけを出した | backend が落ちていた | 502 のときは「サーバーに接続できません」と出すようにした（#93） |
```

</details>
