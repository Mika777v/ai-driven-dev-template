#!/usr/bin/env bash
# PR の前にまとめて流す確認（型チェック・lint・テスト）。手元でも CI（.github/workflows/ci.yml）でも同じものを使う。
# プロジェクトに合わせて、下の「ここに書く」を埋める。どれかが失敗したら止まる。
#
# 使い方:
#   bash scripts/check.sh
set -euo pipefail

cd "$(dirname "$0")/.."

# --- ここに書く（例） ---------------------------------------
# npm run typecheck && npm run lint && npm run test
# ruff check . && ruff format --check . && pytest
# ./gradlew build
# ------------------------------------------------------------

# 同梱の障害解析ツール（tools/errnav）を使わないなら、ディレクトリごと消してよい
if [ -f tools/errnav/tests/run.sh ]; then
  echo "==> errnav のテスト"
  bash tools/errnav/tests/run.sh
fi

# 同梱のシェル（scripts/）の文法と、リポジトリ設定のスクリプトのテスト
echo "==> scripts/ のシェルの確認"
while IFS= read -r f; do bash -n "$f"; done < <(find scripts -name '*.sh' -type f)
if command -v shellcheck >/dev/null 2>&1; then
  find scripts -name '*.sh' -type f -print0 | xargs -0 shellcheck
else
  echo "    （shellcheck が無いので文法の確認だけ）"
fi
bash scripts/github/tests/setup-repo.test.sh

echo "==> markdown の差し替え漏れ（{{...}}）の確認"
# テンプレートのままの値が残っていても CI は落とさない。導入が終わったら、下の行の "|| true" を消して必須にする
bash scripts/find-placeholders.sh || true

echo "done"
