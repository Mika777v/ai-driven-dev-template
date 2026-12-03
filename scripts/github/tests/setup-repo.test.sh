#!/usr/bin/env bash
# scripts/github/setup-repo.sh のテスト。本物の GitHub には当てず、偽の gh（PATH の先頭に置く）で動かす。
# 偽の gh は呼ばれた引数と標準入力を $FAKE_LOG に残し、環境変数で応答を切り替える:
#   FAKE_PRIVATE=true|false     リポジトリが Private か
#   FAKE_RULESETS=ok|403|500    ルールセットの API の応答（403 = 無料プランの Private の応答をまねる）
#   FAKE_EXISTING=<id>          既にある main-protection の ID（空なら無い）
# 使い方: bash scripts/github/tests/setup-repo.test.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
SCRIPT="$ROOT/scripts/github/setup-repo.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/bin"
cat >"$WORK/bin/gh" <<'GH'
#!/usr/bin/env bash
# 偽の gh。"gh api [-X METHOD] PATH ..." だけをまねる
args="$*"
input=""
if [[ " $args " == *" --input - "* ]]; then input="$(cat)"; fi
printf '%s\n' "$args" >>"$FAKE_LOG"
[ -n "$input" ] && printf 'INPUT %s\n' "$(tr -d '\n ' <<<"$input")" >>"$FAKE_LOG"
case "$args" in
  "auth status"*) exit 0 ;;
  *"repos/o/r/rulesets"*)
    case "${FAKE_RULESETS:-ok}" in
      403) echo 'gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)' >&2; exit 1 ;;
      500) echo 'gh: Internal Server Error (HTTP 500)' >&2; exit 1 ;;
    esac
    if [[ "$args" == *"--jq"* ]]; then printf '%s' "${FAKE_EXISTING:-}"; fi
    exit 0 ;;
  "api repos/o/r --jq .private") echo "${FAKE_PRIVATE:-false}"; exit 0 ;;
  *) exit 0 ;;
esac
GH
chmod +x "$WORK/bin/gh"

pass=0
fail=0
check() { # 説明 条件（0 なら成功）
  if [ "$2" = 0 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "NG: $1" >&2; fi
}
has() { grep -qF -- "$1" "$FAKE_LOG"; echo $?; }
hasnt() { if grep -qF -- "$1" "$FAKE_LOG"; then echo 1; else echo 0; fi; }

run() { # 環境変数... -- 引数...
  export FAKE_LOG="$WORK/log"
  : >"$FAKE_LOG"
  local envs=()
  while [ "$1" != "--" ]; do envs+=("$1"); shift; done
  shift
  set +e
  env PATH="$WORK/bin:$PATH" REPO=o/r CODESPACES= "${envs[@]}" bash "$SCRIPT" "$@" >"$WORK/out" 2>&1
  code=$?
  set -e
}

# 1. Private・無料プラン: ルールセットは警告付きで飛ばし、マージの設定と脆弱性の通知は行い、終了コード 0
run FAKE_PRIVATE=true FAKE_RULESETS=403 --
check "Private・無料: 終了コード 0（実際: $code）" "$([ "$code" = 0 ]; echo $?)"
check "Private・無料: スカッシュだけ" "$(has 'allow_merge_commit=false')"
check "Private・無料: 脆弱性の通知" "$(has 'repos/o/r/vulnerability-alerts')"
check "Private・無料: 警告を出す" "$(grep -q 'ルールセット（既定ブランチの保護）を飛ばした' "$WORK/out"; echo $?)"

# 2. Public: ルールセットを作る（必須チェック2つ・直線の履歴・スカッシュだけ）
run FAKE_PRIVATE=false --
check "Public: 終了コード 0（実際: $code）" "$([ "$code" = 0 ]; echo $?)"
check "Public: ルールセットを作る" "$(has '-X POST repos/o/r/rulesets')"
check "Public: 必須チェック ci-ok" "$(has '{"context":"ci-ok"}')"
check "Public: 必須チェック conventional-commits" "$(has '{"context":"conventional-commits"}')"
check "Public: 直線の履歴" "$(has '"required_linear_history"')"
check "Public: マージはスカッシュだけ" "$(has '"allowed_merge_methods":["squash"]')"
check "Public: 警告なし" "$(if grep -q '警告' "$WORK/out"; then echo 1; else echo 0; fi)"

# 3. 既にあれば上書き（何度実行しても同じ状態）
run FAKE_PRIVATE=false FAKE_EXISTING=42 --
check "既にある: 上書き" "$(has '-X PUT repos/o/r/rulesets/42')"
check "既にある: 新しく作らない" "$(hasnt '-X POST repos/o/r/rulesets')"

# 4. --allow-merge-commit: マージコミットも許し、直線の履歴を求めない
run FAKE_PRIVATE=false -- --allow-merge-commit
check "--allow-merge-commit: 終了コード 0" "$([ "$code" = 0 ]; echo $?)"
check "--allow-merge-commit: マージコミットを許す" "$(has 'allow_merge_commit=true')"
check "--allow-merge-commit: 直線の履歴を求めない" "$(hasnt 'required_linear_history')"
check "--allow-merge-commit: ルールセットもマージを許す" "$(has '"allowed_merge_methods":["squash","merge"]')"

# 5. --skip-ruleset: ルールセットに触らない
run FAKE_PRIVATE=false -- --skip-ruleset
check "--skip-ruleset: 終了コード 0" "$([ "$code" = 0 ]; echo $?)"
check "--skip-ruleset: ルールセットの API を呼ばない" "$(hasnt 'rulesets')"

# 6. 想定外のエラーは止まる（Public の 403・500）
run FAKE_PRIVATE=false FAKE_RULESETS=403 --
check "Public の 403: 止まる（実際: $code）" "$([ "$code" != 0 ]; echo $?)"
run FAKE_PRIVATE=true FAKE_RULESETS=500 --
check "Private の 500: 止まる（実際: $code）" "$([ "$code" != 0 ]; echo $?)"

# 7. 知らない引数・--help
run -- --nope
check "知らない引数: 終了コード 2" "$([ "$code" = 2 ]; echo $?)"
run -- --help
check "--help: 使い方を出す" "$(grep -q 'allow-merge-commit' "$WORK/out"; echo $?)"

echo "setup-repo.sh のテスト: ${pass} 件成功・${fail} 件失敗"
[ "$fail" = 0 ]
