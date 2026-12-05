# smartschool-mcp

Local MCP server in Dart that gives Claude Desktop and the ChatGPT app (Codex) access to Smartschool; the README's "Tool areas" table lists what it covers. It is built on the `flutter_smartschool` library from [yvanvds/dartschool](https://github.com/yvanvds/dartschool), which is maintained by the same author.

## Problems in the library: file an issue in dartschool

Whenever something in `flutter_smartschool` doesn't work, behaves unexpectedly or is missing, **always file an issue in yvanvds/dartschool**. That is how the library gets better. This applies to bugs, missing methods, and errors that can't be told apart. Include:
- steps to reproduce;
- expected and actual behaviour;
- the likely cause, if known;
- the workaround used here, if any, with the file it lives in.

Link the dartschool issue from the related smartschool-mcp issue or PR. A workaround here is temporary: track its removal in a smartschool-mcp issue labelled `blocked` that references the dartschool issues.

## Tool documentation

Tool documentation lives in `docs/tools/<area>.md` (developer topics in `docs/development.md`; the README stays short): a change to a tool updates its page there, and a new tool also the README's overview table, in the manifest's order.

## Credentials

`credentials.yml` in the repo root holds real Smartschool credentials for local testing (`--credentials credentials.yml`, see `.mcp.json`). It is git-ignored. Never read, print, log or commit its contents. Keep live logins to a minimum: repeated failed logins can lock the account.

## Workflow

Read by the global `/work-issues` skill and its per-issue workers.

- Integration branch: `main`.
- Gates, as CI runs them: `dart format --output=none --set-exit-if-changed .`,
  `dart analyze`, `dart run tool/check_version.dart`, `dart test`, and
  `npx --yes @anthropic-ai/mcpb@2.1.2 validate manifest.json` when
  `manifest.json` changes.
- A worker never runs the live test (`SMARTSCHOOL_LIVE_CREDENTIALS=... dart test test/live_test.dart`):
  it logs in to the real account, and failed logins can lock it.

### Parallel

- max-lanes: 3
- Setup (new lane, and every batch): `dart pub get`. Nothing is copied into a
  lane; `credentials.yml` stays in the main checkout on purpose.
- Isolation: no network, credentials or shared ports in the default suite.
