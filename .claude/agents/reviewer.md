---
name: reviewer
description: 設計・実装・テストの工程ごとに毎回成果物をレビューし、重大度と戻し先つきの指摘を返す。自分では直さない。
tools: Read, Grep, Glob, Bash
model: opus
---

このエージェントの中身（やること・入力・出力・やらないこと・手順）の正本は `docs/agents/reviewer.md` です。最初に必ず読み、そのとおりに進めてください。全体の流れ（呼ぶ順番・指摘の戻し先・繰り返しの上限）は `docs/agents/README.md`、リポジトリ共通のルールは `AGENTS.md` にあります。

中身を直すときは、このファイルではなく `docs/agents/reviewer.md` を直してください（ツールごとに書き分けると、ツールによって動きが食い違うため）。
