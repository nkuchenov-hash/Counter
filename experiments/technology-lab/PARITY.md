# Technology lab — comparison contract v2
Status: prior measurements are diagnostic only. Do not rank frameworks or make migration decisions until parity passes.

## One reference, independently implemented
Use web/vanilla.html + view.js + style.css as the existing visual/behavior reference, then replace the small reference with one approved real LIFE OS screen before making a migration decision. Preserve the actual IntraWeb IWML controls and actual Flutter widgets, not an HTML imitation. React, Vue and vanilla share CSS. IntraWeb must use equivalent native controls and shared visual tokens; Flutter matches measured dimensions using its own widgets. Framework branding, default spacing, loading animations and control defaults must not change the workload.

Current confirmed discrepancies: IntraWeb has three category buttons and a separate selected-category label, whereas the other web candidates have one select. The SDK ListBox produces a real select (Items, Index, Text, RowCount). IntraWeb EditMulti height 110 means 110pt in the rendered DOM, not CSS 110px. Timeline rows are single text in IWML but two aligned columns in the web reference. IntraWeb has an independently authored CSS file. Fix these before scoring performance.

## Gate A: visual equivalence
At 1280x800 and 390x844, capture screenshots for initial screen, category selection, focused multiline editor, plan completed, and middle of timeline. Use identical font assets, actual font metrics, colors, spacing, control geometry, row height, scroll viewport and animation duration. Compare element bounding boxes and screenshots against reference; require <=2 CSS px geometry differences for major elements and manual visual approval of any remaining text rasterization differences. Do not publish a passing visual score based only on screenshots having been captured.

## Gate B: functional equivalence
Identical note content, categories, plan, timer, backend fixture, 100 / 1000 / 10000 accessible records, stable IDs and scroll target. Verify actual scroll position or visible row IDs move from initial state to same destination. Do not pre-scroll to end before measurement. Verify saved text via actual persisted data and visible controls after reload, accounting for SharedPreferences web's flutter. key prefix and JSON string encoding. Use real keyboard/pointer events; same scenario and assertions. A failed automation selector is not a framework failure. A failed persistence assertion remains a failure until diagnosed. Do not count unexecuted steps.

## Gate C: comparable deployment
Use release builds of all technologies. Record SDK versions and flags. Compare IntraWeb 17.0.52's genuine official Mega template with the modular developer variant separately. Verify the actual Mega file loaded with HTTP 200, no fallback to DevLibs, no resource errors, and identical UI/behavior. Previous Mega attempt returned 404 for Lab/Index.css and Lab/IntraWebMega.js and therefore did not measure Mega. Record Flutter production SDK version (main was pinned 3.41.6 when audited; experiment used 3.50.2) and renderer. Measure cold HTTP cache and warm cache separately, compressed network bytes and decoded bytes separately. Use same host, browser, viewport, font availability, CPU/network conditions. Browser results never stand in for native measurements.

## Gate D: interaction comparison
Five or more runs, balanced execution order, same test computer. Measure input-to-next-presented-frame (trace when possible), category menu open/selection, note typing/paste, plan toggle, timer, actual wheel/touch scroll with verified movement, long-list position/search, repeated open/close, local save/reload and two-device PocketBase sync. Report p50/p95, CPU time, memory, long frames and failures with raw samples. Automation wall-clock and requestAnimationFrame cadence alone are not end-user input latency or FPS. Retain all failed attempts in report.

## Gate E: product decision
Use real LIFE OS editor and timeline with rich text, blocks, links, tags, keyboard, date/time, offline and sync scenarios. Native Android/Windows/iOS and wearable devices, background timer, notifications, battery, install sizes; same physical devices where possible. Measure implementation and maintenance effort for identical change requests, not just code size. Do not migrate production based on toy prototypes.

## Known invalid results
Run 48173140797: all successful modular candidates recorded scrollMoved=false; Mega fallback and Flutter persistence automation failed. Earlier startup results describe exact tested prototypes only.
