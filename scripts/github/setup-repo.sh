#!/usr/bin/env bash
# リポジトリの設定を GitHub の API でそろえるスクリプト。何度実行しても同じ状態になる。
#
# 設定すること（docs/AI_GIT_WORKFLOW.md §8）:
#   1. マージの方式: スカッシュだけ（PR のタイトルと本文がコミットになる）・自動マージ・マージ後にブランチを消す
#   2. 依存ライブラリの脆弱性の通知（Dependabot alerts）
#   3. 既定ブランチの保護（ルールセット main-protection）: PR 必須・必須チェック ci-ok と conventional-commits・
#      force push 禁止・削除禁止・直線の履歴
#
# Private・GitHub 無料プランのリポジトリでは、ルールセット（3）と自動マージが使えない（GitHub の制限）。
# そのときはルールセットを警告付きで飛ばし、1・2 は最後まで行う（終了コード 0）。代わりの守りは
# docs/AI_GIT_WORKFLOW.md §8 の「Private・無料プランのとき」。
#
# 前提:
#   - GitHub CLI（gh）をインストールし、リポジトリの管理者のアカウントでログインしている（gh auth login）
#   - .github/workflows/ci.yml と pr-title.yml が既定ブランチに入っている
#     （まだ無いチェックを必須にすると、どの PR もマージできなくなるため）
#
# 使い方:
#   REPO=<owner>/<repo> bash scripts/github/setup-repo.sh
#   REPO=<owner>/<repo> bash scripts/github/setup-repo.sh --codespace           # Codespaces で動かす場合
#   REPO=<owner>/<repo> APPROVALS=1 bash scripts/github/setup-repo.sh           # チームで使う場合
#   REPO=<owner>/<repo> bash scripts/github/setup-repo.sh --allow-merge-commit  # マージコミットも許す場合
#   REPO=<owner>/<repo> bash scripts/github/setup-repo.sh --skip-ruleset        # ルールセットを設定しない場合
#
# --codespace: Codespaces が自動で入れる GITHUB_TOKEN は権限が狭く、gh はこれを優先して使うので、
#   リポジトリの設定・ルールセットの変更が権限不足で失敗する。このスクリプトの中だけ GITHUB_TOKEN を外し、
#   gh にログインしていなければ gh auth login を始める（対話。管理者のアカウントで）。
#   Codespaces の中（環境変数 CODESPACES=true）で付け忘れたときは、止めて付けるよう案内する
# --allow-merge-commit: 「Create a merge commit」も許す（git subtree で別のリポジトリを取り込む PR など）。
#   そのときは直線の履歴（required_linear_history）を求めない
# --skip-ruleset: ルールセットを作らない・変えない（Private・無料プランで最初から使えないと分かっているときなど）
set -euo pipefail

usage() {
  sed -n '2,/^set -euo pipefail/p' "$0" | sed -e '$d' -e 's/^# \{0,1\}//'
}

APPROVALS="${APPROVALS:-0}"
CODESPACE=0
ALLOW_MERGE_COMMIT=0
SKIP_RULESET=0
for arg in "$@"; do
  case "$arg" in
    --codespace) CODESPACE=1 ;;
    --allow-merge-commit) ALLOW_MERGE_COMMIT=1 ;;
    --skip-ruleset) SKIP_RULESET=1 ;;
    -h | --help) usage; exit 0 ;;
    *) echo "知らない引数: $arg（使えるのは --codespace・--allow-merge-commit・--skip-ruleset・--help）" >&2; exit 2 ;;
  esac
done

: "${REPO:?REPO=<owner>/<repo> を指定してください}"

if [ "$CODESPACE" = 1 ]; then
  echo "==> codespace: GITHUB_TOKEN を外して、gh のログインを確かめる"
  unset GITHUB_TOKEN GH_TOKEN
  if ! gh auth status >/dev/null 2>&1; then
    gh auth login
  fi
elif [ "${CODESPACES:-}" = "true" ] && [ -n "${GITHUB_TOKEN:-}" ]; then
  echo "Codespaces の中です。自動で入る GITHUB_TOKEN では権限が足りないので、--codespace を付けて実行してください" >&2
  exit 1
fi

# 最後にまとめて出す警告
WARNINGS=()
warn() {
  echo "警告: $*" >&2
  WARNINGS+=("$*")
}

echo "==> repository: ${REPO}"
PRIVATE=$(gh api "repos/${REPO}" --jq '.private')
echo "    private: ${PRIVATE}"

# ---------------------------------------------------------------
# 1. 基本設定
#    - マージはスカッシュだけ（--allow-merge-commit でマージコミットも許す）。リベースは使わない
#    - スカッシュ後のコミットは PR のタイトルと本文にする
#    - 自動マージを有効にする（Private・無料プランでは GitHub の制限で効かない）/ マージ後にブランチを消す
# ---------------------------------------------------------------
if [ "$ALLOW_MERGE_COMMIT" = 1 ]; then
  MERGE_COMMIT=true
  MERGE_METHODS='["squash", "merge"]'
else
  MERGE_COMMIT=false
  MERGE_METHODS='["squash"]'
fi

echo "==> repository settings（スカッシュ$([ "$ALLOW_MERGE_COMMIT" = 1 ] && echo "・マージコミット")）"
gh api -X PATCH "repos/${REPO}" --silent \
  -F allow_squash_merge=true \
  -F allow_merge_commit="${MERGE_COMMIT}" \
  -F allow_rebase_merge=false \
  -F allow_auto_merge=true \
  -F allow_update_branch=true \
  -F delete_branch_on_merge=true \
  -f squash_merge_commit_title=PR_TITLE \
  -f squash_merge_commit_message=PR_BODY

if [ "$PRIVATE" = "true" ]; then
  echo "    （Private: GitHub 無料プランでは自動マージ（auto-merge）が効かない。docs/AI_GIT_WORKFLOW.md §8）"
fi

# ---------------------------------------------------------------
# 2. 依存ライブラリの脆弱性の通知
# ---------------------------------------------------------------
echo "==> dependabot alerts"
gh api -X PUT "repos/${REPO}/vulnerability-alerts" --silent

# ---------------------------------------------------------------
# 3. 既定ブランチの保護（Repository Ruleset）
#    - PR 必須（承認数は APPROVALS。1人開発なら 0）
#    - 必須チェック: ci のゲートジョブ ci-ok と、PR タイトルの確認 conventional-commits（pr-title.yml）
#    - force push・削除の禁止。直線の履歴（--allow-merge-commit のときは求めない）
#    - 管理者も例外にしない
# ---------------------------------------------------------------
LINEAR_RULE='{ "type": "required_linear_history" },'
[ "$ALLOW_MERGE_COMMIT" = 1 ] && LINEAR_RULE=''

RULESET_JSON=$(cat <<JSON
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "bypass_actors": [],
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    ${LINEAR_RULE}
    { "type": "pull_request",
      "parameters": {
        "required_approving_review_count": ${APPROVALS},
        "dismiss_stale_reviews_on_push": true,
        "require_code_owner_review": false,
        "require_last_push_approval": false,
        "required_review_thread_resolution": true,
        "allowed_merge_methods": ${MERGE_METHODS}
      } },
    { "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": false,
        "required_status_checks": [
          { "context": "ci-ok" },
          { "context": "conventional-commits" }
        ]
      } }
  ]
}
JSON
)

# ルールセットの API が使えないとき（Private・無料プラン）か。仮決め: #18 Q3
# Private で 403・404 か「Upgrade to GitHub Pro」などの案内が返ったら、プランの制限とみなす。
# Public の 403 は権限不足なので止まる（ログインしているアカウントを見直す）。
ruleset_unavailable() {
  [ "$PRIVATE" = "true" ] && grep -qiE 'HTTP 40[34]|upgrade|GitHub Pro|make this repository public' <<<"$1"
}

# ルールセットの API を呼ぶ。プランの制限なら 3 を返す。それ以外の失敗は止まる
ruleset_api() {
  local out
  if out=$(gh api "$@" 2>&1); then
    printf '%s' "$out"
    return 0
  fi
  if ruleset_unavailable "$out"; then
    return 3
  fi
  echo "$out" >&2
  echo "ルールセットの設定に失敗しました（上のエラーを見る。docs/TROUBLESHOOTING.md）" >&2
  exit 1
}

echo "==> ruleset: main-protection"
if [ "$SKIP_RULESET" = 1 ]; then
  warn "ルールセットは --skip-ruleset で飛ばした。既定ブランチは保護されていない"
else
  set +e
  RULESET_ID=$(ruleset_api "repos/${REPO}/rulesets" --jq '.[] | select(.name=="main-protection") | .id')
  status=$?
  if [ "$status" = 0 ]; then
    if [ -n "${RULESET_ID}" ]; then
      ruleset_api -X PUT "repos/${REPO}/rulesets/${RULESET_ID}" --silent --input - <<<"${RULESET_JSON}" >/dev/null
    else
      ruleset_api -X POST "repos/${REPO}/rulesets" --silent --input - <<<"${RULESET_JSON}" >/dev/null
    fi
    status=$?
  fi
  set -e
  if [ "$status" = 3 ]; then
    warn "Private・GitHub 無料プランのため、ルールセット（既定ブランチの保護）を飛ばした。代わりの守りは docs/AI_GIT_WORKFLOW.md §8"
  elif [ "$status" != 0 ]; then
    exit "$status"
  fi
fi

if [ "${#WARNINGS[@]}" -gt 0 ]; then
  echo "==> 警告（${#WARNINGS[@]} 件）"
  for w in "${WARNINGS[@]}"; do echo "  - $w"; done
fi
echo "done"
