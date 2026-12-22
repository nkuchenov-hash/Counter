# LIFE OS IntraWeb 17 FE client

Independent IW17 implementation: IWML/ACORN markup, IntraWeb.Code and IWCL controls, own domain model, styles, tests and runtime. Never import Vue or Flutter code. Use IntraWeb-native controls and idioms rather than designing around the Vue implementation.

Prepare with `node prepare.mjs`, test independent domain with `node --test domain/notes.test.mjs`. Open the project with the official IntraWeb 17 FE VS Code extension. The official SDK/runtime is not bundled. Genuine IW17 17.0.52 was browser-tested locally in CI on 2026-12-13 (run 49179118912). Do not treat syntax checks as an IW build.

The current screen is only a plain-text Notes prototype source. Production auth and sync are not connected. See screen-registry.json. Official docs: https://www.atozed.com/docs/iw17/introduction.html and https://www.atozed.com/docs/iw17/iwml.html.

SDK discovery verified public package 17.0.52. The browser workflow downloads its genuine runtime into the ephemeral runner, never commits or distributes SDK files, and checks IWML loading, editing and reload. The runtime test is a gate, not evidence of success before CI passes.

## Publication gate (2026-12-23)

The official 17.0.52 VSIX `extension/license.txt` was inspected in [CI run 51200693031](https://github.com/nkuchenov-hash/Counter/actions/runs/51200693031). The beta permits evaluation/testing, prohibits redistribution and production usage. Do not publish or proxy the runtime, even for a public preview, without explicit written rights from Atozed covering FE 17 and web distribution. No SDK files may be committed. Contact: atozed.sales@gmail.com.

After rights are obtained, publish via an independently owned Pages project/site or isolated deployment target (not Counter's replaceable gh-pages tree); pin the licensed SDK, restrict the deployed payload to this client, retain its local-only storage, and verify actual HTTPS page load, first save and reload in Chromium, including zero unexpected external requests. No Flutter or Vue deployment or production PocketBase changes are needed. Note that this prototype stores one draft, not a multi-note library. Public publication and its verification remain blocked pending rights.
