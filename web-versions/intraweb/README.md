# LIFE OS IntraWeb 17 FE client

Independent IW17 implementation: IWML/ACORN markup, IntraWeb.Code and IWCL controls, own domain model, styles, tests and runtime. Never import Vue or Flutter code. Use IntraWeb-native controls and idioms rather than designing around the Vue implementation.

Prepare with `node prepare.mjs`, test independent domain with `node --test domain/notes.test.mjs`. Open the project with the official IntraWeb 17 FE VS Code extension. The official SDK/runtime is not bundled and the IWML/code-behind has not been runtime-tested. Do not treat syntax checks as an IW build.

The current screen is only a plain-text Notes prototype source. Production auth and sync are not connected. See screen-registry.json. Official docs: https://www.atozed.com/docs/iw17/introduction.html and https://www.atozed.com/docs/iw17/iwml.html.

SDK discovery verified public package 17.0.52. The browser workflow downloads its genuine runtime into the ephemeral runner, never commits or distributes SDK files, and checks IWML loading, editing and reload. The runtime test is a gate, not evidence of success before CI passes.
