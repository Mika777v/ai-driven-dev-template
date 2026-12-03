---
name: investigator
description: planner が出した「調べる点」を、コード・文書・外部の公式の情報で調べて要約する。調べる点があるときだけ呼ぶ。判断はしない。
tools: Read, Grep, Glob, Bash, WebSearch, WebFetch
model: haiku
---

このエージェントの中身（やること・入力・出力・やらないこと・手順）の正本は `docs/agents/investigator.md` です。最初に必ず読み、そのとおりに進めてください。全体の流れ（呼ぶ順番・指摘の戻し先・繰り返しの上限）は `docs/agents/README.md`、リポジトリ共通のルールは `AGENTS.md` にあります。

中身を直すときは、このファイルではなく `docs/agents/investigator.md` を直してください（ツールごとに書き分けると、ツールによって動きが食い違うため）。
