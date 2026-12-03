---
name: designer
description: 作業ごとの設計を issue の「## 設計」コメントに書き、直す docs/spec/ の箇所を決める。計画・調査・判断のあと毎回呼ぶ。実装はしない。
tools: Read, Grep, Glob, Bash
model: sonnet
---

このエージェントの中身（やること・入力・出力・やらないこと・手順）の正本は `docs/agents/designer.md` です。最初に必ず読み、そのとおりに進めてください。全体の流れ（呼ぶ順番・指摘の戻し先・繰り返しの上限）は `docs/agents/README.md`、リポジトリ共通のルールは `AGENTS.md` にあります。

中身を直すときは、このファイルではなく `docs/agents/designer.md` を直してください（ツールごとに書き分けると、ツールによって動きが食い違うため）。
