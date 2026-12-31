# Changelog

All notable changes to `autotest_kit` will be documented in this file.

## 0.33.1 — 2026-12-31

### Added
- **Built-in Virtual Printer Studio (`VirtualPrinterHub`, `VirtualPrinterInspector`, `VirtualPrinterStudioPage`):** multi-printer ESC/POS simulator (`:9100` Bill, `:9101` Kitchen, `:9102` Label — all default OFF), dynamic device Wi-Fi IP, UDP `XP0001FIND` discovery, 7 DLE EOT fault modes, per-printer `0–8000ms` delay slider, PNG receipt preview with `TRÙNG ẢNH` / `ẢNH TRẮNG` / `RÁC` badges, dark Console log, LAN Stress Test, dedicated 4-tab Phone UI & 2-column Tablet Split View.

## 0.33.0 — 2026-12-31

### Added
- **Network Chaos & API Fault Injection (`NetworkChaosController`, `showNetworkChaosSheet`):** simulate Offline mode, slow 3G latency (`2s` / `5s`), or one-shot/persistent HTTP errors (`500`, `401`, `400`, `Timeout`, `ConnectionError`) on targeted API endpoints inside `AutoTestDioInterceptor` without toggling device Wi-Fi.
- **API Diff (`ApiDiffEngine`, `ApiDiffPage`):** compare any two recorded API calls side-by-side across Request, Response, and Query parameters with added/removed/changed leaf highlighting.
- **Slow & Duplicate API Filter & Counters:** exposed `AutoTestApiInspector.slowCount` & `duplicateCount`, added `⏱ CHẬM` badge and `Chậm/Trùng` filter chip in `ApiLogInspectorPage`.
- **Batch Clean-State Hook & CSV Export (`AutoTestKitConfig.onResetStateBeforeCase`, `ReplayBatchCsvExporter`):** reset host app state between batch test cases to prevent cascade failures, and export UTF-8 BOM Excel CSV summaries directly from `ReplayCompletedCard`.
- **TextScale UI Stress Toggle (`AutoTestKit.textScaleOverride`, `cycleTextScaleOverride`):** 1-tap `1.0x → 1.25x → 1.5x` simulated system font scale applied only to the wrapped host app.
- **Host-App Custom Inspectors (`AutoTestCustomInspector`, `AutoTestKitConfig.customInspectors`):** plug-in extension slots rendered inside the floating `Thêm` menu for domain-specific tools.
- **Data-Driven Case Datasets (`SavedTestCaseModel.dataSets`, `expandDataSets()`, `showDatasetEditorSheet`):** attach multiple variable rows to a single saved case and replay all rows automatically in one run.
- **Multi-option Config Picker (`AppConfigConditionItem.options`, `VisualConditionConfigPicker`):** 1-tap `CupertinoActionSheet` for non-boolean/enum store configs (e.g. Discount Type) and increased picker limit from 18 to 40.

## 0.25.2 — 2026-12-24

### Added
- **One Discord topic per tester (no bot needed).** A Forum webhook channel can use the `{tester}` placeholder in its topic name (chip `Mỗi tester 1 chủ đề` in the channel editor → `Tester {tester}`). The first report creates the topic named after the tester and the device REMEMBERS its id, so later reports go into the SAME topic (previously every report opened a new topic because the id was only saved by the "test channel" button). A normal (non-Forum) channel rejects topics: the report is now re-sent as a plain message instead of failing.

### Fixed
- **Sending/saving a channel wiped the tester's other settings.** After a successful report, after Session Review and when adding a channel inline, settings were rebuilt from scratch with only the tester name and channels, silently dropping Test Accounts, the active account, the login case and Git/Jira config (the "mất tài khoản kiểm thử" report). They now use `copyWith`.

## 0.25.1 — 2026-12-24

### Fixed
- **Key naming rule now matches what the app really generates.** 0.25.0 suggested `<màn>_tap_<tên>` / `input` / `text` and truncated names at 32 chars, which does NOT match Easy POS (`AutoTestKeyHelper`): the real format is `<màn>_<loại>_<tên>[_<mã dòng>]` with type codes `inp/btn/tap/qty/res/sw/nav/act/txt`, the name taken from the LocaleKeys key of the text (fallback: diacritic-free slug), screen from the normalised route (`/~SALE/ORDER` ⇒ `sale_order`, `/` ⇒ `root`). `KeyNamingRule` now mirrors this, exposes `nameResolver` / `screenResolver` hooks for the app, infers the real screen prefix from already-keyed steps, and `Bổ sung Key` lets the tester pick the widget kind. `Soi Key` suggestions use the same rule.

## 0.25.0 — 2026-12-24

### Added
- **Journey composer (`showComposeJourneySheet`)**: build one journey from ANY steps of ANY cases/templates (part of A + part of B). Tick individual steps (or drag a range), add them to a basket, drag ☰ to reorder, remove, then create. Available from `Ghép hành trình` in the case library and `+ Ghép Case/Mẫu` in Case Studio (which can now reorder the picked steps).
- **Split a journey (`✂ Tách case`)**: cut a long journey into several small reusable cases by tapping the scissors line between steps, or `Gợi ý theo màn` (cut when the screen changes).
- **Run order (`showRunOrderSheet`)**: when several journeys are selected, choose which runs first before the batch starts; the selection order is also the default order.
- **Replace an action**: the step editor can change a step's action (Chạm / Nhập chữ / Vuốt / Ẩn bàn phím / Đóng popup), its swipe direction, Key and visible label — for UI that changed since recording.
- **`Bổ sung Key` (`KeyNamingRule`, `showFillMissingKeysDialog`)**: type the Key for Key-less steps (rule-generated suggestion, validity check, rule explained in the dialog) in the post-recording list and in Case Studio, optionally applying it to every other case with the same screen + label. The rule is documented in README and shown in "Gửi Dev thiếu Key".
- **Built-in sample templates (`AutoTestSampleTemplates`)**: Đăng nhập, Tìm kiếm, Tạo đơn, Thanh toán, Thêm sản phẩm, Cuộn danh sách — installed from `📚 Nạp mẫu testcase có sẵn` into the shared-templates group (idempotent).

### Fixed
- **Bug report "does nothing"**: any internal error while sending (screenshot render, session build…) is now shown as a visible failed result instead of being swallowed; added an end-to-end widget test (floating bar → Báo lỗi → form → send).

## 0.24.0 — 2026-12-24

### Added
- **Pick the Key-less steps and send them to the Dev (`openMissingKeyReport`)**: in the post-recording step list (`SessionReviewPage`) and in Case Studio (`SavedCaseStepsSheet`) there is now `Chọn bước thiếu Key (N)` / `☑ Thiếu Key (N)` to tick every step that has no Key in one tap, and `Gửi Dev thiếu Key (M)` / `📨 Gửi Dev (M)` which opens the Bug Reporter pre-filled (category Missing Key): the screen, one line per step (`#3 [Nút bấm] "Thêm món"`) and a suggested Key (`order_tap_them_mon`). The tester can still tick/untick individual steps first, then pick the Dev/channel and send.

### Fixed
- Step list header overflowed on phones: the Key/Assert badges were squeezed next to the title; they now sit on their own wrapped row under the title (`RecordedStepsCard`).

## 0.23.1 — 2026-12-24

### Improved
- **Selecting steps no longer turns the list red (`RecordedStepTile`)**: a ticked step now uses the calm blue selection style (checkmark, border, background) instead of the danger red. Selection is used to run / keep / create a case from steps, so red wrongly looked like an error next to the amber `Thiếu Key` badge. Red now only means a real problem (an API error note on the step).

## 0.23.0 — 2026-12-24

### Added
- **Smart scroll-to-find during replay (`ReplayScrollFinder`)**: when a step's widget (Key or text) is not on screen (scrolled out of view, longer list on this device, changed order) replay no longer gives up or blind-swipes the screen center. It scrolls the SAME list the tester used (anchored on the recorded widget bounds, so tablet side panes work), one overlapping page at a time, checks the target after EVERY swipe, detects the end of the list (content stops changing) and reverses, then tries horizontal rows (chips/carousels). Starts after 0.9s (was 3s), works for Key and text targets, capped at 30 swipes, and never runs for optional steps.

## 0.22.1 — 2026-12-24

### Fixed
- **Swipes now replay exactly like the tester's finger (`RecordedStepModel.swipePath`)**: replay used to swipe at a fixed screen-center spot with a fixed distance, so a swipe on a category row, a cart pane or a short list only worked "sometimes". The recorder now stores the exact start/end point (screen %) and duration (`"x1%,y1%>x2%,y2%@ms"`); replay reproduces the same spot, distance and speed, then waits for the list to settle before the next step. Persisted in saved cases, share codes and YAML (`path:`).
- Short scroll nudges (24–47px) are now recorded as swipes with their exact path instead of being silently dropped (drag-and-return still records nothing).

## 0.22.0 — 2026-12-24

### Added
- **Run or create a new case from selected steps inside Case Studio (`SavedCaseStepsSheet`, `SavedCasesPage`)**:
  - Tick any subset of steps in a saved journey and tap **`▶ Chạy (N)`** to immediately replay ONLY those N selected steps on the live app (or **`▶ Chạy thử`** to run the current draft without saving).
  - Tap **`+ Tạo Case (N)`** to create a brand-new saved case directly from ONLY those N ticked steps in 1 tap without modifying the original case.

## 0.21.1 — 2026-12-24

### Fixed
- **Bug Reporter usability on narrow phones (`AnnotationCanvasStep`, `BugAnnotatorBottomBar`, `overlay_navigation_actions.dart`)**:
  - Fixed horizontal overflow on narrow mobile screens (`<= 390px` or scaled fonts) where the `"Viết mô tả lỗi"` button in `AnnotationCanvasStep` was pushed off-screen and unclickable; made toolbar buttons compact and responsive (`"Mô tả lỗi"` on narrow phones) wrapped in `Expanded`.
  - Wrapped `captureCurrentScreen` in `_openBugReporter` with `try/catch` and added a clear toast if `Navigator` is missing, so tapping `"Báo lỗi"` on mobile always opens the Bug Reporter cleanly even if screenshot capture fails.
  - Added single-line ellipsis + compact padding to `BugAnnotatorBottomBar` buttons on narrow phones.

## 0.21.0 — 2026-12-24

### Added
- **Selective journey step checkboxes in Bug Reporter (`BugJourneyStepsCard`, `BugAnnotatorController`, `SubmitBugReportUseCase`)**: testers can tick exactly which recorded steps (with quick Select All / Clear All) to attach to a bug report instead of dumping the entire session.
- **Compact, 1-tap collapsible Replay HUD (`ReplayHudOverlay`, `ReplayRunningCard`, `ReplayCompletedCard`)**: reduced HUD width (`460 -> 360px`), single-row scrollable speed/control chips, and added a 1-tap collapse button (`^`) on both the Running and Completed cards so testers can shrink the panel into a tiny draggable pill and inspect the app screen unobstructed.

### Fixed
- **Floating AutoTest button disappearing after "Báo thiếu Key cho Dev" in `Key X-Ray` (`overlay_xray_actions.dart`, `screen_capture_service.dart`, `overlay_report_helpers.dart`)**: wrapped screenshot capture (`captureImage`), X-Ray compositing (`renderKeyXrayImage`), X-Ray scan/rescan, Assert Pin scan/rescan, and `_reportMissingKeysToDev` in complete `try/catch/finally` guards so `_isKeyXrayOpen = false` and `_isOverlaySheetOpen = false` are always restored and a clear toast is shown on error, preventing the floating AutoTest bubble from ever getting permanently hidden.

### Refactored
- **Modularized all 41 oversized files across `lib/`**: every single `.dart` file in `autotest_kit/lib/` is now strictly `<= 300` lines while preserving 100% of public APIs and passing all unit/widget tests.

## 0.20.3 — 2026-12-24

### Improved
- **Clear Undo feedback while recording & in Case Studio:**
  - Tapping `Undo` on the floating toolbar now drops any trailing silent `routeChange` together with the real user action (`undoLastActionStep()`) and immediately shows a clear toast banner: `↩ Đã hoàn tác Bước #N: <thao tác> (còn M bước)` (or `Chưa có bước nào để hoàn tác`), so testers never wonder whether Undo worked or accidentally tap it 2–3 times.
  - Case Studio `Undo` banner now displays the exact action that was undone along with the remaining step count.

## 0.20.2 — 2026-12-24

### Fixed
- **Built-in team channels now reach devices that already have saved settings.** `loadSettings()` returned `settings.json` as-is, so channels embedded by a newer build (`AUTOTEST_CHANNELS_JSON` from `.build/.env.autotest`) never appeared on a device that had opened the app before. Saved values are now overlaid on the build-time defaults (`mergeWith`): the tester keeps their own channels and selection, and new team channels are appended automatically. Testers can still add their own channel in the picker.

## 0.20.1 — 2026-12-24

### Added
- **Expected API errors (negative tests):** a step tagged `⚠️ API lỗi sau bước này` now has a `✅ Lỗi này là ĐÚNG (kỳ vọng bị từ chối)` button in the session review. It pins an `apiResponse` assertion expecting an error right after the step (e.g. selling an out-of-stock item must be rejected).
- Replay no longer freezes on an API error that an assertion right after the step declares expected (`error` / `4xx` / `reject` / code >= 400); such errors are also excluded from the final error count.

## 0.20.0 — 2026-12-24

### Added
- **Pause on hidden API errors:** with `Dừng khi lỗi` on, an HTTP/business error returned by the previous step freezes the run with the exact endpoint, status and message (retry = redo the step that caused it).
- **Shorter failure banner:** one headline line plus `▼ Xem thêm` for the long popup/key diagnosis.
- **Strict match mode** (`🎯 Khớp chặt`, `InAppReplayEngine.strictMatch`): act only when exactly one widget carries the Key; no similar-Key fallback across routes/devices; ambiguity is reported. Every resolved step now logs `[AUTOTEST_REPLAY] key=... -> ... [how matched] at (x,y)`.
- **Persisted HUD choices** (`replay_prefs.json`): speed, pause-on-failure and strict match survive restarts (`ReplayPrefsStore`).
- **Suspicious-step tag while recording:** a tap/input followed within 8s by an API error gets a red `⚠️ API lỗi sau bước này…` note in the step list (use the trash icon to delete accidental steps).
- Auto case title now includes the time: `Hành trình order 10:56 (14 bước)`.

## 0.19.0 — 2026-12-24

### Added
- **Pause on failure** (`InAppReplayEngine.pauseOnFailure`, default ON, toggle chip `🛑 Dừng khi lỗi` on the running HUD): when a step fails the run freezes with a red banner showing the exact error and three choices — `↻ Thử lại bước`, `⏭ Bỏ qua, chạy tiếp`, `⏹ Dừng case`. Set `pauseOnFailure.value = false` for unattended runs.

## 0.18.9 — 2026-12-24

### Added
- Replay speed control on the running HUD: `Nhanh` (default) / `Vừa` (0.9s) / `Chậm` (2.2s) pause after every step, plus `⏸ Tạm dừng` / `▶ Tiếp tục` so a tester can watch the run and react when something goes wrong.

## 0.18.8 — 2026-12-24

### Added
- The replay completion card always offers `🔁 Chạy lại N case` (previously a rerun button appeared only when some case failed, so an all-pass run could only be closed).

## 0.18.7 — 2026-12-24

### Fixed
- Replay verifies that a tap recorded right before a route change (e.g. closing the print preview, opening/closing a sheet) really navigated. App buttons ignore taps while a page transition is locked, so the replayed tap was silently dropped and the run stayed on the old screen. The tap is now repeated (up to 2 times) and the step fails with a clear message if the screen still did not change. Next step also waits for the transition to settle.

## 0.18.6 — 2026-12-24

### Added
- Saved case card shows `Ghi dd/MM HH:mm · Chạy dd/MM HH:mm` (or `Chưa chạy`) so cases with the same auto title are distinguishable.

## 0.18.5 — 2026-12-24

### Changed
- Recorded taps now also store `tapLocalPercent`: the exact tap spot relative to the matched widget. Replay finds the widget by Key, then taps that same spot with a real pointer event (like the user), instead of invoking a semantics action on whichever child node came first.

## 0.18.4 — 2026-12-24

### Fixed
- Tap on a transparent popup/dropdown scrim (plain `GestureDetector`, no label) is recorded as `dismissOverlay` instead of a tap on the page widget hidden underneath (new `TopBarrierProbe` using Flutter's real render hit-test).
- Replay of `dismissOverlay` no longer taps a blind coordinate: it only taps a point verified to be an empty scrim (recorded point first, then screen edges), otherwise skips.

## 0.18.3 — 2026-12-24

### Fixed
- **Eliminate phantom taps during scrolling & overlay touches (`AutoTestActionRecorder`, `AutoTestFloatingOverlay`)**:
  - Track active pointer ID and peak displacement (`handlePointerMove`): short scroll nudges (`18px..47px` >= Flutter `kTouchSlop`) and drag-and-return gestures no longer record phantom `tap` steps on product cards underneath the finger.
  - Record any drag `>= 48px` as `swipe` regardless of duration (slow scrolls > 1.5s no longer turn into phantom taps).
  - Ignore orphan `handlePointerUp` events with no matching `handlePointerDown`, and replace the `_pointerOnOverlay` boolean with a per-pointer `_ignoredPointers` set so tapping/dragging the AutoTest floating toolbar never leaks a phantom tap to the screen behind it.

## 0.18.2 — 2026-12-24

### Fixed
- **Critical stepper / icon button hit-test & replay coordinate accuracy (`SemanticsHitTester`, `AutoTestActionRecorder`, `ReplayTargetResolver`, `ReplayStepExecutor`)**:
  - In `SemanticsHitTester.hitTest`, sort nested keyed widgets strictly by smallest area BEFORE `hasLabel` so icon-only child buttons (e.g. `qty_minus_*`, `qty_plus_*`, close `X` buttons with empty text labels) always beat larger text-bearing parent containers (e.g. `inp_quantity_*` with value `"1"`).
  - Collect unkeyed icon-only interactive buttons in `SemanticsHitTester._collect` and prevent large keyed wrappers from swallowing strictly smaller interactive sub-buttons (while still keeping keyed inputs over their inner `EditableText`).
  - Stop writing screen-relative `tapPointPercent` onto keyed/labeled recorded `tap` steps (fixing a critical bug where screen `"90%,47%"` was misinterpreted during replay as widget-local `"90%"`, causing taps on a left-side `-` button to replay on the right-side `+` button!).
  - Preserve full backward compatibility for both legacy `<= v0.18.1` saved recordings (tapping widget center when `bounds != null`) and Maestro YAML `tapOn: { id, point }` relative taps (`bounds == null`).
  - Support `qty`, `nav`, `sw` key prefixes in cross-device Phone↔Tablet suffix matching.

## 0.18.1 — 2026-12-24

### Added
- **Discord Thread / Forum support** (`ReportChannelModel.threadId`, `threadName`, `extractDiscordThreadId`, `effectiveDiscordUrl`):
  - Paste any Discord Thread link (`https://discord.com/channels/.../<thread_id>`) or enter a Forum topic title (e.g. `Vi ↔ Dev Hải`) inside `ChannelEditorDialog`.
  - 1-tap **"Chọn nhanh kênh team có sẵn"** chips in `ChannelEditorDialog` so QA can create per-`Tester ↔ Dev` topic channels without copying/pasting Webhook URLs.
  - `DiscordWebhookReporter` automatically passes `?thread_id=...` or creates a Forum thread via `thread_name` + `wait=true`, returns the created `channel_id` in `referenceKey`, and posts follow-up copyable links inside the same thread.

### Fixed
- **User-journey Recorder accuracy (`AutoTestActionRecorder`, `SemanticsHitTester`, `DraftYamlBuilder`)**:
  - Snapshot `SemanticsHitTester.hitTest`, route, and keyboard state on `pointerDown` (before child `onTap` mutates UI or pops a dialog/dropdown).
  - Preserve strict chronological order `[tap] -> [routeChange]` when a tap synchronously pushes/pops a route.
  - Respect active route/modal z-order (`scopesRoute` + `root.transform` scale) in `SemanticsHitTester.hitTest` so taps inside Dialogs/BottomSheets never punch through to hidden background buttons.
  - Listen directly to the focused `TextEditingController` with initial-text diffing: eliminates dropped keystrokes on fast submit and eliminates phantom `input` steps when focusing an unedited field.
  - Handle `onPointerCancel` cleanly so cancelled gestures never turn the next tap into a fake swipe; preserve `swipe` direction & split-pane (`left`/`right`) in `DraftYamlBuilder`.

## 0.18.0 — 2026-12-23

### Added
- **Nhập YAML trực tiếp** (Kho case → Nhập Case): dán YAML do AI sinh (một hoặc nhiều file, ngăn cách bằng `# ===== file: <path>.yaml =====`). Có bước **xem trước** trước khi lưu; case vào nhóm `ai_import`, id `yaml_<slug>` (upsert, không bị Git sync / bundle ghi đè).
- `MaestroYamlCaseParser.parseWithReport` + `MaestroParseReport`: liệt kê lệnh chưa hỗ trợ (`captureId`, `repeat`...), tuỳ chọn `assertApi*` bị bỏ (`equalsText`...) và subflow `runFlow` thiếu file. `parse` giữ nguyên chữ ký.
- `ImportYamlCasesUseCase` (`preview` thuần + `commit`).
- `_ai_prompt.md`: mục **Ví dụ mẫu (EX)**, danh sách lệnh app chạy được, hướng dẫn gộp nhiều file; `AutoTestKitConfig.aiPromptExamples` để app cắm ví dụ thật.

## 0.17.8 — 2026-12-23

### Added
- `AutoTestKit.disable(wipeStorage: true)` / `AutoTestKitConfig.wipePersistedData()`: delete settings, saved cases, baseline maps and the secrets blob when access is revoked.
- `AutoTestKitConfig.onSecretStoreError`: secret store read/write/delete failures are reported instead of silently swallowed.

### Fixed
- A failed `secretStore.read` no longer lets a later `saveSettings` overwrite the intact secrets blob with an incomplete one.

## 0.17.0 — 2026-12-21

### Added
- **Excel-Style Tap-to-Build Visual Formula Mode (`VisualFormulaBar`, `AssertPinMapOverlay`, `AssertRuleSheet`, `AutoTestFloatingOverlay`):**
  - Tap any result cell (e.g. `90.000đ`) → **`🧮 Ghép công thức kiểu Excel`** → tap individual UI cells directly on screen (`v1`, `v2`, ...) + quick operators (`+`, `−`, `×`, `÷`, `(`, `)`, `1`, `100`, `⌫`).
  - Displays live evaluation & match badge (`✅ KHỚP! (v1 - v2 = 90000)`) and automatically emits `captureVar` steps for each tapped cell plus the final `assertFormula` step — zero manual variable naming required.

## 0.16.0 — 2026-12-21

### Added
- **Interactive `📌 Nhớ số (biến)` & `🧮 Công thức` Builder (`AssertRuleSheet`, `AutoTestActionRecorder`):**
  - Added `capturedVariables` & `addCaptureVarStep` on `AutoTestActionRecorder`.
  - Testers can pin any live UI number as a variable (`ton_dau`, `sl_them`), tap clickable variable & operator chips (`+ - * / ( )`), choose ready-made example templates (`ton_dau - sl_them`, `ton_dau + sl_them`, `gia * sl - giam_gia`), and see an instant live calculation preview comparing against the current screen value.

## 0.15.0 — 2026-12-20

### Added
- **Discord Replay Summary Attachments (`DiscordWebhookReporter.sendReplaySummary`, `AutoTestFloatingOverlay`):**
  - Automatically attaches up to 4 auto-fail PNG screenshots (`ReplayCaseOutcome.screenshotBytes`) via multipart upload when QA taps `📤 Gửi báo cáo tổng kết lên Discord`.
- **Bundle `sourceBranch` Display (`AutoTestBundledSuiteLoader`):**
  - Reads optional `"sourceBranch"` from `autotest_bundle.json` and tags bundled case groups (`<group> · <branch>`) so QA always knows which test branch a build contains.
- **1-Tap `Phiếu lỗi` Copy Chip (`SavedCaseCard`):**
  - Failed case cards now show a 1-tap `Phiếu lỗi` button copying a clean Jira/Discord-ready ticket (Case, Title, Build, Route, Group/Branch, Key counts, Failure note).

## 0.14.0 — 2026-12-19

### Added & Fixed
- **`scrollUntilVisible` Full Support (1,173 usages in Easy POS suites):**
  - `MaestroYamlCaseParser` now parses `scrollUntilVisible:` (`element`, `direction`, `maxScrolls`, `optional`), `swipe:`, `clearAndInputText:`, and `eraseText`.
  - `InAppReplayEngine` polls target visibility before scrolling, flips Maestro direction (`DOWN` -> swipe finger up), stops immediately once found, and respects `optional: true`.
- **Reliable `hideKeyboard` & Unblocked Mobile Rail:**
  - `dismissKeyboard` now calls `SystemChannels.textInput.invokeMethod('TextInput.hide')` in addition to `unfocus()`.
  - Default floating rail dock position moved from `0.58` → `0.24` so it no longer overlaps host app bottom-right support FABs.
- **Regex + Inline `(?imsx)` Flags on `text:` Assertions (`v0.13.2`):**
  - Multiline product/company cards like `"(?s).*Lẩu Nướng Hà Phong.*"` and `".*Soju.*"` now match reliably.

## 0.13.0 — 2026-12-19

### Added
- **Baseline API Payload Fingerprint & False-Pass Prevention (`ApiFingerprintModel`, `SavedTestCaseModel.apiFingerprints`, `InAppReplayEngine`):**
  - Automatically snapshots compact business metrics (`req.<array>.length`, `totalAmount`, `quantity`, `discountAmount`, etc.) for mutation requests (`POST`/`PUT`/`PATCH`/`DELETE`) whenever a case passes.
  - Subsequent replays compare live calls against the baseline so runs that silently drop items (e.g. Run 1 bought 4 items, Run 2 had 1 out of stock and bought 3 items with HTTP 200) **automatically FAIL** with exact diff messages (`req.products.length mong đợi 4, thực tế 3`).
- **Negative Test Case Support (`isExpectedNegativeError`):**
  - When QA marks a case **`Đạt`** despite an API returning an expected `4xx`/business error, the fingerprint records `isError: true`. Future replays returning that same expected error **PASS cleanly**, while unexpectedly returning `200 OK` or `500` **FAIL explicitly**.
- **Early Login Failure Abort & Auto-Fail Screenshot Capture (`InAppReplayEngine`, `ReplayCaseOutcome.screenshotBytes`):**
  - Aborts batch replay immediately if `onEnsureLoggedIn` fails (instead of running 30 cases logged out), and captures PNG screenshot bytes automatically on unattended auto-fail runs.

## 0.12.0 — 2026-12-19

### Added
- **Failed Case Reason Summary in `ReplayCompletedCard`:**
  - Displays the short failure note for each failed case (capped at 4 items + `+N case lỗi khác…`) right above the `🔄 Chạy lại X lỗi` button so QA immediately sees why each case failed before re-running.
- **Safe Team-Sharing Config Code (`AutoTestSettingsController.exportTeamConfigCode`, `AutoTestSettingsPage`):**
  - QA leads can now copy a single `autotestkit://cfg/...` line containing ONLY shared Discord/webhook channels (`moduleTags`) and Git repo config — stripping personal `testerName` and `testAccounts` passwords. Importing a team code preserves each teammate's local name and test accounts.

## 0.11.0 — 2026-12-19

### Added
- **On-Device Contextual `📍 Màn này (N)` Filter (`SavedCasesController`, `SavedCasesFilterBar`, `SavedCasesPage`):**
  - Automatically detects the active screen route and highlights a 1-tap `📍 Màn này (N)` filter chip so Testers see all relevant cases for the exact screen they are testing without scrolling.
- **Module-to-Channel Auto-Routing (`ReportChannelModel.moduleTags`, `ChannelEditorDialog`, `BugAnnotatorController`, `SessionReviewController`):**
  - Channels can now specify comma-separated route/module keywords (e.g. `bill, order, payment`). Bug & session reports automatically pre-select the owning Dev's Discord channel(s) based on the active screen/module.
- **Per-Build Regression Badges (`SavedTestCaseModel.previousStatus`, `lastTestedVersion`, `SavedCaseCard`):**
  - Tracks previous verdict and build version on every replay verdict update, surfacing instant `🆕 Lỗi mới (<build>)`, `🎉 Đã fix (<build>)`, and `Build <build>` badges directly on each case card.

## 0.10.0 — 2026-12-19

### Added
- **Unattended Auto-Run Mode (`Chạy thông suốt`) & 1-Tap Discord Summary (`InAppReplayEngine`, `ReplayState`, `SavedCasesBottomBar`, `ReplayCompletedCard`, `DiscordWebhookReporter.sendReplaySummary`):**
  - Added a `Chạy thông suốt` toggle right inside `SavedCasesBottomBar`. When enabled, `InAppReplayEngine` runs through the entire selected queue without pausing per case: clean runs (`0` step, API, payload, or Baseline Map regressions) are automatically marked `Đạt`, failures are marked `Đang lỗi` with detailed notes, and unreachable start routes are cleanly skipped so batch runs never hang.
  - Added a 1-tap `📤 Gửi báo cáo tổng kết lên Discord` button on `ReplayCompletedCard` to post a consolidated Pass/Fail/Skip summary embed to all connected Discord channels.
- **Shared Team Baseline Screen Maps in Bundles (`AutoTestBundledSuiteLoader.parseScreenMapsJson`):**
  - `AutoTestKit.init` now unpacks optional `"screenMaps"` from `autotest_bundle.json` directly into `BaselineScreenMapStore` (preserving any newer local tester baseline with `overwriteExisting: false`).

## 0.9.0 — 2026-12-18

### Added
- **On-Device Baseline Screen Key-Map Store & Live Diff Engine (`BaselineScreenMapStore`, `ScreenMapDiffModel`, `BaselineDiffCard`):**
  - Save any screen's golden Semantics Key map right inside **Soi Key** (1-tap `Lưu Bản chuẩn`) or automatically when marking a recorded session as Baseline.
  - Instantly compares live screens against their saved Baseline in **Soi Key** (`KeyXrayHud` + `BaselineDiffCard`) AND automatically at the end of every replayed case in `InAppReplayEngine`, flagging 🔴 missing keys, 🟡 changed/missing labels, and 🟢 newly added keys.
- **Continuous Multi-Assert Visual Map Mode (`AssertPinMapOverlay`):**
  - Tapping **Kiểm tra** during recording now immediately overlays the full visual UI map (and searchable list picker) so QA can see every field at once, tap & configure expected values for multiple fields **continuously back-to-back** (with live `✓` badges & pinned counter), and only exit when tapping **`Xong (N)`**.

## 0.8.0 — 2026-12-18

### Added
- **Full Real-World Maestro YAML Execution Parity (`MaestroYamlCaseParser`, `AutoTestBundledSuiteLoader`, `ReplayTargetResolver`, `InAppReplayEngine`, `FormulaEvaluator`):**
  - **Recursive `runFlow:` inlining:** Resolves relative paths (e.g. `../../subflows/dismiss_android_dialogs.yaml`) against bundled `subflows` & peer flows with cycle/depth guards so dependent subflows never go missing.
  - **`optional: true` + per-step `timeout: <ms>`:** Optional popups/dialogs cleanly skip without failing the test run when absent; explicit `timeout` overrides default wait duration.
  - **Regex `id:` matching:** `ReplayTargetResolver` automatically evaluates regex patterns in `semanticsId` (e.g. `(sheet_)?product_filterproduct_(?:btn_common_action_apply|btn_product_apply)`).
  - **`captureVar` + `assertFormula` (`FormulaEvaluator`):** Captures live UI counts/currency values (`"42 sản phẩm"`, `"125.000đ"`) into per-case runtime variables and evaluates arithmetic formulas with tolerance.
  - **2-Level Submodule/Feature Grouping:** `flows/<submodule>/<feature>/file.yaml` cleanly groups as `<submodule>/<feature>` in `SavedCasesPage`.

## 0.7.0 — 2026-12-18

### Added
- **Build-Time Pre-Bundled Feature Test Suites (`AutoTestBundledSuiteLoader`, `AutoTestKitConfig.bundledSuiteJsonLoader`, `SavedCasesStore.syncBundledCases`):**
  - Host apps/build scripts can now pre-package selected feature test cases (`.yaml`/`.yml` Maestro flows or `.json` cases) directly into a lightweight Flutter asset (e.g. `assets/autotest_bundle.json`) at build time.
  - Testers install the APK/IPA and immediately see the feature's ready-to-run cases (`Gói sẵn · <feature>`) inside **Kho Case & Chạy lại** with **ZERO Git login, ZERO tokens, and ZERO setup**.
  - Smart bundle sync automatically swaps stale `bundle:*` cases when a new build packages a different feature, while preserving QA's prior Pass/Fail verdicts and locally recorded cases.

## 0.6.0 — 2026-12-18

### Added
- **On-Device GitLab (Self-Hosted & Cloud) + GitHub Test Suite Sync & Push (`GitCaseRemoteDatasource`, `SyncGitCasesUseCase`, `PushCaseToGitUseCase`):**
  - Connect a GitLab (default) or GitHub repository once in **Settings → Kho Test Case Git** (or pre-seed via `--dart-define-from-file=.env.autotest.json` using `AUTOTEST_GIT_*`).
  - Pull `.yaml` / `.yml` (Maestro) and `.json` test flows directly onto phone/tablet with folder-based grouping, search, `Git` filter, and 1-tap `Chọn hết` — zero PC/USB required.
  - Push newly recorded cases straight back to GitLab/GitHub from `SavedCasesPage`.
- **Maestro YAML Flow Parser (`MaestroYamlCaseParser`):**
  - Zero-dependency parser converting Maestro `.yaml`/`.yml` files (`# Title`, `# Case`, `# Route`, `# Expected`, `# Role`, header `env:`, `tapOn`, `inputText`, `assertVisible`, `assertNotVisible`, `extendedWaitUntil`, `back`, `scroll`, `hideKeyboard`) into replayable `SavedTestCaseModel` instances.
- **Per-Device Test Accounts & Dynamic Credential Templates (`TestAccountProfileModel`):**
  - Save one or multiple isolated test accounts (`${USERNAME}`, `${PASSWORD}`, `${TENANT_CODE}`/`${TAX_CODE}`, plus custom `KEY=VALUE` variables) locally per device (or pre-seed via `AUTOTEST_LOGIN_*` / `AUTOTEST_ACCOUNTS_JSON`) so multiple QA devices can run the exact same GitLab test suite **concurrently without session/data collisions**.
  - `AutoTestActionRecorder` now records masked password inputs as `${PASSWORD}` (never plaintext) and `InAppReplayEngine` dynamically resolves `${...}` / `{{...}}` placeholders for `input`, `tap`, and `assertPin` (plus `env:` fallbacks and clear missing-variable errors).
  - `PushCaseToGitUseCase` automatically sanitizes/parameterizes the active account's username, password, tenant code, and custom variables into `${USERNAME}`, `${PASSWORD}`, `${TENANT_CODE}` before committing to GitLab/GitHub so real credentials are never leaked.
  - Added optional `AutoTestKitConfig.isLoggedInProvider` and `AutoTestKitConfig.onEnsureLoggedIn` hooks + `loginCaseId` support for automatic pre-suite login before batch runs.
  - Added `TestAccountsCard`, `TestAccountEditorDialog` in `AutoTestSettingsPage`, and `ActiveAccountBar` quick-switcher in `SavedCasesPage`.

## 0.5.1 — 2026-12-18

### Fixed
- **Direct `SemanticsAction.tap` Execution + Monotonic Pointer Lifecycle in `InAppReplayEngine`:**
  - `SemanticsHitTester.captureVisualKeyItems()` now resolves the live `SemanticsOwner` and `tapActionNodeId` (self, tappable descendant, or immediate tappable parent) for every scanned widget.
  - `ReplayPointerDriver.performTap()` invokes `semanticsOwner.performAction(tapActionNodeId, SemanticsAction.tap)` directly through Flutter's Semantics Engine so `InkWell`, `BaseButton`, `BaseTap`, `GestureDetector`, and `TextField` ALWAYS receive the tap — fixing cases where the blue tap ripple appeared on screen but the button did not respond.
  - Upgraded the raw pointer fallback (`dispatchTap` / `dispatchSwipe`) to emit full `PointerAddedEvent` → `PointerDownEvent` → `PointerUpEvent` → `PointerRemovedEvent` lifecycles with monotonic `timeStamp` and unique `device` IDs.

## 0.5.0 — 2026-12-18

### Added & Fixed
- **Responsive Vertical Control Bar on Mobile (`MiniControlBar`):** Automatically switches to a sleek, compact vertical glass rail docked on the screen edge when width `< 600px` so narrow phones never overflow horizontally, while tablets/landscape keep the horizontal capsule bar.
- **Start-Screen Auto-Navigation & Guided Resume (`InAppReplayEngine`):**
  - Added optional `AutoTestKitConfig.onNavigateToRoute` callback so replay automatically navigates to the saved case's starting screen before executing step 1.
  - When a case starts on a different screen that cannot be auto-navigated (e.g. requires dynamic arguments), replay pauses cleanly in `ReplayPhase.waitingStartScreen` showing the required route, auto-starts the moment QA navigates there, or offers 1-tap `▶ Chạy luôn từ màn này`.
- **Pinpoint Key Tap Alignment (Fixes "Lệch" Taps During Replay):**
  - Calibrates Semantics coordinates directly against `RenderView`'s live `rootSemanticsNode.transform` scale, skips `isHidden` off-screen cached list items, and clips `logicalRect` to the visible screen bounds.
  - Disambiguates duplicate `semanticsId`s across repeated list/grid items using recorded `fallbackLabel`, interactivity, and nearest recorded bounds.
  - Makes `ReplayHudOverlay` pointer-transparent (`IgnorePointer`) during synthetic tap/swipe dispatch so taps near top AppBar/Search widgets never get swallowed by the Replay HUD.

## 0.4.3 — 2026-12-18

### Improved
- **Soi Key now detects ALL unkeyed dynamic output values (money, quantities, counts, date/time):** Removed the `_isDynamicNoiseText` exclusion in `SemanticsHitTester.captureVisualKeyItems()` and added `VisualKeyItem.isDynamicValue` so unkeyed dynamic results (e.g. `125.000đ`, `3`, `18/12/2026`) are flagged in red with `'Thiếu Key · Kết quả'` and smart key suggestions (`<screen>_result_amount`, `_result_datetime`, `_result_value`).
- **Interactive Priority in `SemanticsHitTester.hitTest`:** Interactive keyed widgets (buttons/taps/inputs) now always take precedence over nested non-interactive keyed text nodes when tapped at the same coordinate.

## 0.4.2 — 2026-12-18

### Architecture (Barrel `*_src.dart` Imports)
- Added `*_src.dart` barrel files for every layer & presentation feature (`models_src.dart`, `domain_src.dart`, `data_src.dart`, `config_src.dart`, `capture_src.dart`, `network_src.dart`, `recorder_src.dart`, `replay_src.dart`, `reporters_src.dart`, `storage_src.dart`, `theme_src.dart`, `widgets_src.dart`, `presentation_src.dart`, plus `<feature>_src.dart` and `<feature>/widgets/widgets_src.dart`).
- Eliminated 100% of `../` relative imports across `lib/` (0 occurrences remaining), replacing them with canonical `package:autotest_kit/src/.../*_src.dart` imports.

## 0.4.1 — 2026-12-18

### Architecture
- Moved all 5 `TextEditingController`s, default metadata generation, and DI factory (`fromKit`) out of `SessionReviewPage` into `SessionReviewController` (**259 → 178 lines**, zero `setState` in View).
- Added `SavedCasesController.fromKit()` DI factory and shared `ReportStatusBanners` widget across `SessionReviewPage` and `BugAnnotatorPage`.

## 0.4.0 — 2026-12-18

### Architecture (Clean Architecture & Modular Split Refactor)
- **Strict 3-Layer Clean Architecture (`domain/` → `data/` → `presentation/`):**
  - **Domain layer:** Added abstract `SavedCasesRepository` interface and single-responsibility UseCases (`ImportSavedCasesUseCase`, `BackupSavedCasesUseCase`, `DeleteSavedCaseStepsUseCase`, `ShareSavedCaseUseCase`, `ExportSessionUseCase`, `SubmitBugReportUseCase`).
  - **Data layer:** Extracted `RemoteCaseFetcher` (`Dio` HTTP datasource) and `SavedCasesRepositoryImpl` wiring local `SavedCasesStore` + remote fetcher behind `SavedCasesRepository`.
  - **Presentation layer (Thin Views + `ChangeNotifier` Controllers + Page-Scoped Co-location — zero 1,000-line monolith files):**
    - `SavedCasesPage` (**1,134 → 250 lines**) + `SavedCasesController` + `SavedCasesFilterBar`, `SavedCaseCard`, `ImportCaseDialog`, `SavedCaseStepsSheet`, `SavedCasesBottomBar`.
    - `SessionReviewPage` (**1,075 → 253 lines**) + `SessionReviewController` + `SessionMetadataCard`, `RecordedStepsCard`, `SessionReviewBottomBar`.
    - `BugAnnotatorPage` (**935 → 346 lines**) + `BugAnnotatorController` + `BugDescriptionCard`, `BugApiAttachmentCard`, `BugAnnotatorBottomBar`.
    - `AutoTestSettingsPage` (**742 → 277 lines**) + `AutoTestSettingsController` + `QuickConnectGridCard`, `ConnectedChannelsCard`.
    - `ApiEntryDetailPage` (**834 → 492 lines**) + `api_json_field_list.dart`, `ApiDiagnosticsTab`.
    - `KeyXrayOverlay` (**1,317 → 246 lines**) + `KeyXrayPainter`, `KeyXrayHud`, `KeyXrayDetailCard`, `KeyXrayListCard`.
    - `ReplayHudOverlay` (**635 → 242 lines**) + `ReplayVerdictCard`, `ReplayCompactPill`, `ReplayRunningCard`, `ReplayCompletedCard`.
    - Shared presentation widgets: `recorded_step_tile.dart` and `missing_channel_dialog.dart`.
  - **Replay Engine Modularization:** Split `InAppReplayEngine` (**713 → 354 lines**) into `replay_state.dart`, `ReplayTargetResolver`, and `ReplayPointerDriver`.
- **Unit Testability:** Added pure unit test suite `test/saved_cases_controller_test.dart` exercising `SavedCasesController` and Domain UseCases via an in-memory `SavedCasesRepository` with zero Flutter widget overhead.

## 0.3.3 — 2026-12-18

### Added & Improved
- **Live Key Status & Visible Label Capture on Every Action:**
  - `SemanticsHitTester.hitTest` now automatically collects the descendant visible label even when a widget is wrapped in `AutoTestKey` (storing both `semanticsId` and `fallbackLabel` simultaneously).
  - While recording, a non-blocking translucent live pill briefly flashes on each tap/input (`🟢 Có Key · Bước 3: Chạm "Tạo đơn"` vs `🟠 Thiếu Key · Bước 4: Chạm "Huỷ"`) so QA immediately sees key coverage in real time.
- **Plain-Vietnamese `humanAction` Line for Testers:** Every step in `SessionReviewPage`, `SavedCasesPage`, and `ReplayHudOverlay` now shows a clear human-friendly action line (e.g. `Chạm "Tạo đơn"`, `Nhập "10000" vào ô "Số tiền"`) above the `Có Key` / `Thiếu Key` badge and technical Key ID.
- **Multi-Select Step Deletion with Confirmation Dialog:** Both `SessionReviewPage` and the new **`Xem bước`** sheet inside `SavedCasesPage` allow tapping to select 1 or multiple steps (`Chọn tất cả` / `Xoá (K bước)`) with an iOS `CupertinoAlertDialog` confirmation popup before deleting and re-indexing.

## 0.3.2 — 2026-12-18

### Fixed
- **Strict Semantics Key Waiting & Animation Stability in `InAppReplayEngine`:**
  - When a recorded step has a `semanticsId`, `InAppReplayEngine` now **strictly waits up to 10s for that exact `semanticsId`** (displaying live `⏳ Đang chờ Key "..." (2.4s/10s)...` on the HUD) and **NEVER** falls back prematurely to substring label matching or blind stale coordinates (`tapPointPercent` / `bounds`).
  - Requires **2 consecutive stable position checks (`<= 4px` drift)** before tapping so it never misses buttons mid-transition animation.
  - Stops cleanly with an explicit Vietnamese failure message if the target Key/Label does not appear within timeout.
- **Smarter Clipboard Pre-fill (`SavedCasesPage` & `AutoTestSettingsPage`):** Only pre-fills import dialogs when Clipboard actually contains a URL, `autotestkit://` code, or JSON.

## 0.3.1 — 2026-12-17

### Added & Improved
- **Import Directly from Discord Attachment Link (No Long JSON Copy!):** In `SavedCasesPage` (`Nhập`), QA can simply long-press any `_session.json` or `autotest_cases_backup.json` file on Discord → **Copy Link** (`https://cdn.discordapp.com/...`) and paste that 1-line URL — the app fetches and restores the case(s) automatically in under a second.
- **1-Tap Cloud Backup to Discord (`Sao lưu`):** Uploads the entire on-device Saved Cases library (`autotest_cases_backup.json`) to any connected Discord channel so losing or wiping a device never loses saved cases.
- **Ultra-Compact GZIP Share Codes (`autotestkit://casez/...`):** Shrunk single-case share codes 5–10× via `gzip` + slim field serialization so copying via chat stays short and effortless.

## 0.3.0 — 2026-12-17

### Added
- **On-Device In-App Replay & Tester Verification (`Chạy lại` — NO PC / NO USB / NO ADB required!):**
  - **`SavedCasesStore` (`saved_cases.json`):** Automatically saves recorded flows and reported bug flows right on the phone/tablet (persisted across app updates & restarts), with 1-tap `autotestkit://case/...` share & import codes between devices.
  - **`InAppReplayEngine`:** Pure-Flutter replay engine using `GestureBinding.instance.handlePointerEvent`, `SemanticsHitTester`, and `EditableTextState` to automatically tap buttons, fill text fields, swipe, dismiss keyboards, verify `Kiểm tra` asserts, and detect any new API/Payload errors during replay — complete with a glowing blue tap indicator!
  - **`SavedCasesPage` (`Chạy lại` button right on `MiniControlBar`):** Apple iOS grouped UI to filter (`Tất cả` / `Đang lỗi` / `Đã đạt`), multi-select cases (or 1-tap **`Chọn lỗi`**), and tap **`▶ Chạy lại & Hỏi tôi`** right on the device.
  - **Draggable `ReplayHudOverlay`:** Floats cleanly over the live app while replaying, then pauses at the end of each case asking **"Dev đã làm ĐÚNG chưa?"** (`✅ Đúng rồi` → next case, `❌ Vẫn lỗi` → captures screenshot & opens Bug Annotator pre-filled for Dev, `🔄 Chạy lại case này`, `⏭ Bỏ qua`).

## 0.2.6 — 2026-12-17

### Added
- **1-Tap Save Bug Case & Re-Verify Immediately (`⚡ Lưu Case Lỗi & Chạy xác thực bug ngay`):**
  - In Dashboard Tab 2 (`Hộp thư Ghi thao tác`), QA can save a recorded bug session into `flows/bug_repro/`, automatically register it in `failed_cases.txt`, switch to Tab 1, and immediately replay it in Guided Verify mode to confirm whether the bug reproduces consistently.
  - Dropzone now also accepts `_draft.yaml` / `.yml` files downloaded straight from Discord/Jira and offers 1-tap save to `flows/bug_repro/` + instant replay verification.

## 0.2.5 — 2026-12-17

### Added
- **Interactive Guided Replay & Tester Verification Mode (`GuidedVerifyRunner` in Web Control Panel):**
  - **Individual Test Case Picker:** Expand any suite (`▸`) in Tab 1 to tick exact `.yaml` test cases (or click **"Chọn case FAIL"** in 1 tap) instead of running whole suites blindly.
  - **Run & Ask Tester (`👀 Chạy & Hỏi Tester từng case`):** Automatically replays all repetitive steps of each selected case on the connected device, captures a live ADB screenshot, and pauses with a clear Verification Card asking **"Dev đã làm ĐÚNG chưa?"** (`✅ Đúng rồi (PASS → Case tiếp)`, `❌ Chưa đúng (FAIL → Báo Dev kèm ảnh & log lên Discord)`, `🔄 Chạy lại case này`, `⏭ Bỏ qua`), plus optional **"Chỉ dừng hỏi ở case FAIL"** mode.
  - **Auto-Persisted `failed_cases.txt` & 1-Tap Discord Summary:** Cases marked `Chưa đúng` automatically populate `failed_cases.txt` for instant re-testing once Dev fixes them.

## 0.2.4 — 2026-12-17

### Improved
- **Draggable & Collapsible `Soi Key` HUD:** The `Soi Key` floating bar can now be dragged freely anywhere on screen (`onPanUpdate`) and collapsed in 1 tap (`Thu gọn bảng`) into a compact draggable pill so it never obscures the host app's AppBar or controls behind it.
- **Smart Opposite-Side Inspector Card:** Tapping a keyed/missing box in the lower half of the screen automatically places the inspector detail card at the top (and vice versa) so it never covers the inspected widget.

## 0.2.3 — 2026-12-17

### Fixed & Improved
- **Pre-Send Channel Guard (`BugAnnotatorPage` & `SessionReviewPage`):** Submitting a bug report or recorded flow when no Webhook/Jira channel is connected (or no Dev is selected) now immediately shows an iOS `CupertinoAlertDialog` prompting **"Gắn Webhook ngay"** or **"Chỉ lưu trên máy"** instead of silently saving locally and hiding the Send button.
- **Honest Submit Button & Top-Pinned Results:** Removed the misleading `+ 1` local counter from the Send button (now displays the actual target Dev name, e.g. `Gửi tới Dev Hải`, or `Chưa gắn Webhook · Bấm để gắn`). Delivery status banners now appear right at the **top** of the screen (with auto-scroll to top) and offer a **"Thử gửi lại"** retry button whenever any channel fails.

## 0.2.2 — 2026-12-17

### Added & Improved
- **Live Visual Key X-Ray Overlay (`Soi Key`):** Moved **`Soi Key`** permanently onto `MiniControlBar` (usable anytime without starting a recording). Draws green boxes directly over keyed widgets (with ID tags) and red dashed boxes over unkeyed widgets right on top of the live UI, with iOS frosted HUD filtering (`Tất cả` / `Thiếu Key` / `Có Key`), searchable element list, and tap-to-inspect with 1-tap `Copy Key ID` / `Copy gợi ý` / `Copy code`.
- **1-Tap Send Missing-Key Screenshot to Dev (`Gửi Dev`):** Directly from `Soi Key` (either for all missing keys on the screen or a single tapped red widget), composites numbered red dashed boxes (`#1`, `#2`, ...) right onto the app screenshot and opens `BugAnnotatorPage` pre-filled with `BugCategory.missingTestId` (`Thiếu Key Autotest`), route, coordinates, and auto-suggested snake_case keys matching `#1..#N` on the image so QA just picks the responsible Dev's channel and sends!
- **Dev Name First in Webhook Connector:** Reordered `ChannelEditorDialog` so **`Tên Dev / Kênh nhận *`** sits prominently right above **`Link Webhook *`** and validates that a Dev/channel name is entered before saving, making multi-Dev channel switching crystal clear for QA.

## 0.2.1 — 2026-12-17

### Improved & Fixed
- **Smarter Default Bug Category:** Opening Bug Report from the floating bar now defaults to `UI vỡ / lệch` instead of erroneously defaulting to `Lỗi API / Server` due to unrelated background API errors from earlier screens; API categories only pre-select when opened from API Inspector or when API fields are pinned.
- **Clearer Plain-Vietnamese Labels:** Renamed technical `Assert` → **`Kiểm tra`** and `Quét màn` → **`Lưu Key`** with clear 1-line explanations for non-technical QA testers.
- **Clean Return to App:** Tapping "Quay lại ứng dụng" after submitting an API bug from `ApiEntryDetailPage` now pops straight back cleanly instead of getting stuck inside the API detail screen.

## 0.2.0 — 2026-12-17

### Redesigned & Fixed
- **Authentic Apple iOS (Cupertino HIG) Design System:** Redesigned `AutoTestColors`, `AutoTestPageShell`, `AutoTestCard` (inset grouped light `#F2F2F7` + `#FFFFFF` sections with uppercase iOS headers & `0.5px` hairline dividers), frosted glass `MiniControlBar`, `CupertinoSlidingSegmentedControl` in API Detail & Dev Picker, and `CupertinoSwitch` (`#34C759` Apple Green) across all screens.
- **Fixed Large JSON `"raw"` Fallback in API Inspector:** Structured smart truncation (`maxListItems` + valid JSON object trimming) + `FormData` & JSON-string decoding ensures large 100 KB+ real API responses remain 100% valid, searchable, field-by-field JSON instead of collapsing into an unreadable `raw` string.

## 0.1.10 — 2026-12-17

### Improved
- Removed narrow `720px` width clamp on `AutoTestPageShell` so Settings, Tester Identity, Bug Annotator, Session Review, and API Inspector expand comfortably across full tablet width without cramped margins.

## 0.1.9 — 2026-12-17

### Added
- **Per-Dev Webhook Switcher (`ChannelPickerSection`):** QA can store unlimited Dev/Project webhooks (e.g. `Dev Hải`, `Dev Tùng`, `Dev Nam`, `Jira POS`) and switch target Dev in 1 tap (`Chọn 1 Dev` radio mode or `Gửi nhiều kênh` multi-select) right inside Bug Annotator & Session Review — automatically remembering the active Dev for subsequent reports in the same task, plus a 1-tap **"Chỉ chọn kênh này"** shortcut in Settings.

## 0.1.8 — 2026-12-17

### Added
- **Persistent Multi-API Bug Pin Tray:** `AutoTestApiInspector` now keeps pinned JSON fields across multiple APIs and across screen closes/reopens (`pinnedFields` & `pinnedApiSeqs`). Both `ApiEntryDetailPage` and `ApiLogInspectorPage` show **"Ghim thêm API khác"** + **"Gửi tất cả (N lỗi · K API)"**, and automatically clear the tray once submitted via `BugAnnotatorPage`.

## 0.1.7 — 2026-12-17

### Improved
- **Direct 1-Tap API Bug Reporting from Pinned Fields:** Both `ApiEntryDetailPage` and `ApiLogInspectorPage` now show a sticky **"Gửi báo lỗi ngay (N trường đã ghim)"** button when opened standalone, launching `BugAnnotatorPage` pre-filled with the pinned JSON fields, API trace, and `Wrong API Payload` category so pinned data bugs are never lost.

## 0.1.6 — 2026-12-17

### Fixed & Improved
- **Redesigned `ApiEntryDetailPage`:** Replaced the raw `TabBar` (which blended into host-app AppBar themes) with a crisp, high-contrast segmented tab bar (`Request`, `Response`, `cURL & Chi tiết`) using `AutoTestPageShell`.
- **Complete Request Tab:** Now displays Request Body, Query Parameters (so `GET` APIs never appear empty), and redacted Request Headers, plus a 1-tap `JSON gốc` dark-theme code view toggle.

## 0.1.5 — 2026-12-17

### Fixed
- Fixed `A TextEditingController was used after being disposed` crash when dismissing the Config Restore dialog (`AutoTestSettingsPage`) or JSON Field Pin dialog (`ApiEntryDetailPage`) while the dialog pop animation was still finishing.

### Improved
- **Ultra-Fast 1-Box Assert & Stop UX:** `SessionReviewPage` now auto-fills Case Code, Module, and Journey Title so QA only fills 1 box ("Kết quả ĐÚNG là gì?") or taps a 1-tap quick chip, plus a 1-tap **⭐ Đánh dấu BẢN CHUẨN (Baseline)** switch (`isBaseline: true` in JSON, Screen Maps & Discord embed). `AssertRuleSheet` simplified to a single pre-filled expected-value box with 1-tap confirm.

## 0.1.4 — 2026-12-17

### Added
- **Auto Screen Key Map Snapshots (`ScreenSnapshotModel`, `SemanticsHitTester.captureScreenSnapshot`):** Automatically captures a normalized map of all visible Semantics IDs -> static labels plus unkeyed static texts on every visited screen (and on-demand via the **`Quét màn`** button for Dialogs/BottomSheets). Dynamic item suffixes (`_sp123`), prices, and timestamps normalize cleanly to `<DYNAMIC_ITEM>`, `<NUMBER>`, and `<DATETIME>` to prevent false diffs.
- **Golden Baseline Diff CLI (`tools/diff_screen_maps.py`):** Merges golden screen contracts (`--update-baseline`) and diffs new runs to catch missing keys, deleted UI lines, and changed/broken translations with non-zero exit code on regression.
- Automatically exports `<stem>_screen_maps.json` locally and attaches it to Discord reports.

## 0.1.3 — 2026-12-17

### Added
- **Smart Assert Pinning (`AssertRuleSheet`, `AssertRuleType`):** Tapping an element in `📌 Assert` mode opens a quick verification sheet letting QA specify exact Pass/Fail rules (`Phải hiển thị`, `Khớp chính xác`, `Chứa chuỗi`, `Không hiển thị`, or `Theo công thức` for dynamic amounts/stock) — exported cleanly into Maestro YAML, Excel CSV `Ky_Vong`, and AI Prompt.

## 0.1.2 — 2026-12-17

### Improved
- **Unified Modern UI & Webhook Hub:** Redesigned `AutoTestSettingsPage`, `ChannelEditorDialog` (sleek modal bottom sheet with 1-tap Paste, auto-detect channel kind, and inline Ping test), `BugAnnotatorPage`, `SessionReviewPage`, `ApiLogInspectorPage`, `MiniControlBar`, and `DockedEdgeHandle` with a cohesive responsive design system centered cleanly on tablets (`maxWidth: 720`).
- **Smart Keyboard & Modal Dismiss Capture:** Automatically detects blank-area keyboard dismissal (`- hideKeyboard`) and modal/dialog scrim dismissal (`point: "X%,Y%"`), and deprioritizes full-screen `"Hộp thoại"`/`Dialog` route wrapper nodes in `SemanticsHitTester`.
- **Lean `session.json` for Discord Preview:** Moved `bugs` and `flutterErrors` to the top and stored compact `apiSummary` inside `session.json` (full request/response payloads stay in `api_trace.json`), shrinking `session.json` from ~477 KB to ~15 KB.

## 0.1.1 — 2026-12-17

### Improved
- Added explicit `bool? enabled` parameter to `AutoTestKit.wrap(child: ..., enabled: ...)` so host apps can toggle the toolkit on/off directly via any compile-time or runtime flag (e.g. `const bool.fromEnvironment('AUTOTEST')`).
- Guarded `AutoTestDioInterceptor` and `AutoTestRouteObserver` with `isEnabled` so passing `enabled: false` guarantees true zero-overhead no-op behavior even if attached unconditionally.

## 0.1.0 — 2026-12-17

### Added
- **Floating Edge-Docked Overlay (`AutoTestFloatingOverlay`):** Draggable control bubble that docks to a slim 20px edge handle with live `REC`, `API!`, and `DATA!` badges plus clean `RepaintBoundary` capture.
- **In-App Action Recorder (`AutoTestActionRecorder`):** Live `SemanticsNode` hit-testing (with `devicePixelRatio` scaling), text input capture with automatic password masking, swipe/route tracking, `FlutterError` overflow capture, and draft YAML generation.
- **Runtime API Inspector & Plug-in Payload Guard (`AutoTestApiInspector`, `AutoTestPayloadValidator`):** 50-entry ring buffer, automatic secret redaction, `cURL` export, duplicate/slow API detection, and domain payload validation even on HTTP `200 OK`.
- **Interactive Screenshot Bug Annotator (`BugAnnotatorPage`):** Draw rectangles, freehand circles, arrows, and redaction boxes directly on captured screenshots (`dart:ui` PNG merge) plus tap-to-pin wrong Request/Response JSON fields.
- **Dynamic Multi-Channel Reporters (`AutoTestReporter`, `ReportChannelModel`):** Local disk backup, Discord Webhook, Jira Automation Webhook, Jira REST API (auto-attaching Jira link into downstream chat notifications), and generic Slack/Lark/Custom Webhook — each user binds their own channels locally.
- **Local Web Control Panel (`tools/dashboard/`):** Pure Python 3 stdlib 5-tab dashboard (Run Center with SSE live console, Recorder Inbox, Reports & Flaky analytics, Lint & Key Contract Check, and Settings).
- **Session-to-YAML Converter (`tools/import_recorded_session.py`):** Converts `session.json` (or ADB-pulled sessions) into dynamic-selector YAML with regression `assertApiPayload` guards.
- **Sample Adapter & Demo App:** Standalone runnable `example/` app and sample `adapters/pos_sample/pos_bill_payload_validator.dart`.
