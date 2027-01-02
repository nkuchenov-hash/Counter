# R11 remaining concrete decision package (test-only)

As of 2027-01-01. No pending item below has been silently applied. This is a
repo review plan, not explanatory text inside the visual catalogue.
Production Android/Web unchanged. R10 latest delivered scope; R11 privacy gate
blocked separately. User's explicit field and taxonomy approvals are already
integrated, and per-screen order/real contexts are approved, but new concrete
visual/behavior repairs still require explicit assent.

## 1. Genuine interactive stand actions (no false success)

- NoteCard: current direct click opens a simplified two-field dialog; proposed
  route through the actual existing NoteEditor with the same synthetic note.
  Actual side-by-side 390 both themes and direct comparison test4/4
  `libfile_4fd9cdb2ceac81918fac551de125c1f1`. Table context uses a handmade
  operations menu; connect the real Notes block options as in
  `libfile_5ab6c375a4348191b0053f635614c4cd`. Current native tests reproduce
  both real existing routes; app source not changed after precise tool denial.
- Plan Play (also Calendar and grouped list): current Plan highlight changes
  but no interval is created. Existing Records start callback sequence should
  create a **synthetic** interval linked to sourcePlanId, stop the prior interval
  at exact start. Actual test-only comparison before
  `libfile_7d9cecf8b9c081918199edcccaa6bd92` and after
  `libfile_c47c3f652cb481918e9cc397530642eb`.
  Verified old.end==new.start and stable synthetic sourcePlanId, Plan rendering
  unchanged. Do not send backend request or mutate user data.
- Export: actual CSV/JSON generation currently stores bytes in memory but tells
  user file was saved. Before `libfile_c87a1e19add88191a9579f8ccd5960f1`;
  honest disabled-only fallback `libfile_6fde07f05ae88191b979a4f9eaa71cc5`
  keeps prepared counts/no false success. Recommended final scope: actual
  deliberate browser download of generated synthetic file, exact bytes and
  filename verified, no external network, no personal file access. Browser
  download not yet proven; do not treat disabled fallback as final.
- Editor actions currently change button label to invented saved/deleted/stopped
  without an actual draft/interval. Use real local record/editor mutation or
  generic callback specimen with original labels; no false success.
- Tags retry/create currently flip loading or replace whole list with hardcoded
  new tag. Use actual local TagManager and typed memory port; preserve existing
  tags. PersonCard click currently changes selected name, use actual existing
  local person editor where mutation is supported.
- Sleep external connection/sync/recovery currently simulates remote success.
  Keep explicit Cloud/Device/Busy state selectors as honest visual specimens
  and disable actual remote actions in standalone. Test-only nullable callback
  fixture prepared; no screen source edits. Audio: existing playing state
  selector valid but clicking Play only toggles state. Use actual bundled
  nonmusical 2-second synthetic local playback and existing editable transcript
  surface, no microphone, AI transcription, device storage or fake playback;
  alternative disabled Play with explicit state specimen. Existing account
  services remain inaccessible. Header timezone real local selector choice,
  Viktor offline actual draft/thread-only, no AI account/mic/send, need exact
  approved fixture transitions.
- Source paths and actual semantic distinctions in
  review-evidence/r11-truthful-actions-gate/ACTION_AUDIT.md
  and r11-settings-context/PRIVACY_AUDIT.md (local evidence).
  Real Export/Plan comparisons native4/4.

## 2. Real Notes and contacts layout, modal lifecycle

- Notes grid normal320 actual checklist/tag preview/status overflow. Proposed
  limit preview to available natural height, preserve outer card/title/tag/date;
  when checklist count and full date cannot fit, show full date, keep complete
  count in editor/semantic data. 8/8 separate actual tests, wider252 pixel
  identical themes. `libfile_41a71581ab888191926ba31c4d725da4`
  and `libfile_a0ff6232aa808191b45710ec10752e00`.
- Actual desktop list status header/row columns mismatch and clip date.
  Shared measured162 status width, preserves row bounds/title positions.
  `libfile_18fba7b9c0148191a026fd45894ac6e9`, 6/6.
- Existing radial animation invalid endpoint1.02 and overshooting opacity
  assertions; proposed bounded opacity/interval only, final geometry unchanged,
  native2/2 `libfile_109abad36fe8819182e0c7f0f48197cc`.
- Contacts mobile actual identity+4 action labels overflow259. Shared
  AppSettingsActionRow adaptive only if insufficient, desktop pixel identical,
  6/6 `libfile_5f9b9617ede481918eb4a503d2716af0` light,
  `libfile_dfb978682b188191a2eb9fec038fb0ce` dark.
- TagManager, PersonEditor, CircleEditor and shared path stage Add actual
  controller disposal before route reverse transition completes; common
  DialogControllerLifetime uses TransitionRoute.completed, no geometry change,
  actual isolated create/edit6/6 including keyboard/dismiss/reverse. Not applied.

## 3. Shared visual roles and actual consumers

- Desktop dark header white surface/almost-white foreground; actual before
  `libfile_1d8fa69cc4bc8191927b9b33aeb6f239`, after surface token only
  `libfile_0878fffa5ff081918fbaf9ede489b9ed`. Light and geometry unchanged.
  Logo white-on-white needs separate exact dark glyph semantic choice.
- Stats chart axis 48→52 logical pixels for 16/600 text and actual overhang,
  no duplicate tick endpoints; normal chart y geometry unchanged; 4/4,
  390 `libfile_fc11799635e081919518b7bdf5b99f15`→
  `libfile_04b1d3f976108191b159c936ea861849`.
  Additional 6-hour variant overflow discovered in direct sweep, not yet
  repaired by this axis-only proposal.
- **Plan 44dp expanded legacy button proposal REJECTED** by Nick (2027-01-02):
  do not apply `libfile_e51e227c18d88191bd0061cb74ff1ebb` or change current
  PlanCard height, button geometry, spacing, appearance or behavior. Existing
  normal list controls remain exactly as they are; timed variants remain
  untouched. Source-only exact audit recovered from V5e archive:
  `AppButton.iconOnly` already supports compact32 via AppIconButtonSize.s,
  but ordinary substitution cannot preserve current pixels/behavior. Actual
  Play custom rounded triangle24×26 offset+2, transparent idle and special
  hover colors, Menu circle and actual PlanCardTokens alpha; legacy GestureDetector
  semantics differ from common IconButton20 + material keyboard/focus/press/
  disabled/tooltip. A possible future **typed common Button compatibility
  variant** must preserve original painter/colors/geometry/interaction
  exactly, only ordinary list scope; do not introduce arbitrary per-screen
  style hooks. Prove real pixel/layout/state/callback parity before any source
  changes; no timed migration. No source changes and no claimed pixel pass.
  Cloud SDK reset, durable exact source archives intact; restore environment
  for test-only proof. Any accessibility/visual changes are separate consent.
- Other legacy button candidates still pending, not automatically approved:
  Notes list `libfile_ffb942444e2481918d6a257f9597ec3a`, Notes desktop
  `libfile_691fee19af0c81919d7318d4355cd2c3`, Paths
  `libfile_4a0a535e46d48191820d6858d71a2d7d`. Preserve current geometry unless
  specifically approved; never blindly stretch compact/duration-bound roles.
- Proved unused non-Time direct Plan micro/compact/large branches, no real
  callsites (non-Time always medium, Time actually uses five bands).
  Old micro direct sample overflow26
  `libfile_598f54489a2c8191ada7ea2941bfcd2a`.
  Remove only exact unreachable non-Time options after precise consent; actual
  Time bands retained. Tool denied prior deletion, no bypass.

## 4. Compact calendar proposal (not applied)

Actual compact month, date cell full44 target, one neutral small dot if plans
exist without time/count/stack, preserves date selection and genuine selected
day detail below; 390 top493→330dp, lower area342→505dp. 12/12 isolated,
`libfile_0f54c9ab404c81919240d17ce887595d` overview,
six weeks `libfile_c7c1f036aba881918de616227a2e531b`, desktop
`libfile_cc7187c9d9608191a201fdb497a26a45`, dark
`libfile_5f14a7d751b0819189b2ca1113248416`. No new split calendar until
explicit consent, earlier tall version rejected.

## 5. Native direct-full property sweep (snapshot before latest repair)

135 live direct entries × 4 width/themed cases = 540/540, 7,032 control
changes, 6,972 rebuilt values verified. Not all public API covered: 20 entries
with separately deferred complex controls. Eight unique entries had failures:
CalendarMonthGrid and CalendarWeekCompactStrip (preview sizing, actual route
tests separate; host defaults changed/tested6/6 and gallery recheck pending),
PlanTimeTaskCard non-Time micro and conflict variant, NoteCard list narrow
preview, StatsVisualOverview 6h, PlanningTimelineBoundsSheet invalid dynamic
values, nested ComponentPlaygroundPage state identity (review-only keyed
repair made, precise tests pending), EditorV45Collapsible stale finder/source
classification pending. Full-scroll global gallery pre-repairs failed across
both themes 390/1440, do not claim readiness until verified. Calendar stress
actual low 540 area with dense day remains source overflow, separate from
route-faithful preview defaults. Bounds actual valid start -3..min(23,end-1)
and end start+1..27; default07→27, current both selectors offer all31 values
and clamp15 invalid steps per theme/width. Proposed only actual legal choices
in standalone controls, no change to real slider or persistence.
Detailed JSON receipts and source fingerprint separate; no suppression of
errors. The 68 meaningful semantic families, 274 declarations and at least
one genuine scoped stand each do not establish all variants or full route
coverage. Keep actual component/child relationship graph rather than fake
stands for internal classes.

Latest source-only recoverable checkpoint 165 files
`libfile_9837d388feb08191b9fbaa979a382aa2` SHA256
`e2347a3190d76a0a3ea36ff7aab46d18e854e21af74fc6381ee837a80629acd2`,
no unsafe compiled JS, no private data. Follow exact privacy gate alongside.
