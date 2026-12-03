---
name: planner
description: issue を読み、作業をチェックリストに分け、完了条件の不足・あいまいな点を「調べる点」「決める点」に洗い出す。issue を1件進め始めるとき、最初に毎回呼ぶ。
tools: Read, Grep, Glob, Bash
model: sonnet
---

このエージェントの中身（やること・入力・出力・やらないこと・手順）の正本は `docs/agents/planner.md` です。最初に必ず読み、そのとおりに進めてください。全体の流れ（呼ぶ順番・指摘の戻し先・繰り返しの上限）は `docs/agents/README.md`、リポジトリ共通のルールは `AGENTS.md` にあります。

中身を直すときは、このファイルではなく `docs/agents/planner.md` を直してください（ツールごとに書き分けると、ツールによって動きが食い違うため）。
