# VedicVivah Flutter App — Complete Static Code Audit

**Repository:** harshbhatt2106/Vedic_Flutter
**Branch:** flutter-development
**Audit date:** 2026-12-17
**Audit type:** Static code inspection only (read-only). No source files were modified. `flutter analyze` was run; no physical device or emulator testing was performed — this report does not claim runtime/device validation anywhere.
**Rule followed throughout:** audit only, no code changes, no commits/pushes.

> **Note on working tree:** at the time of this audit, `git status` showed ~45 modified files not yet committed (across admin, user, mentor, advertiser, auth screens, plus `app_config.dart`, Android launcher assets, and `MainActivity.kt`). This audit was run against the **current working tree** (the live file contents on disk), not against the last commit (`28e503c`). If you intend to compare findings against a clean commit, note that some of these files differ from HEAD.

---

## 1. Methodology

The app was split into 5 audit scopes, each inspected file-by-file in full:
1. **Auth module** (login, registration x2, forgot/force-change password, role landing) + core API/session/error infrastructure
2. **User module** (14 files — dashboard, payment checkout, privacy, references, interests, panel shell, photos, profile editor, profile visibility, tools, workspace incl. chat + ads, chat realtime service, design system)
3. **Mentor + Advertiser modules** (8 screens + shared realtime service)
4. **Admin module part 1** (shell, dashboard, members, mentor management, mentor requests, pending requests, payment history, profile, activity log)
5. **Admin module part 2** (master data x4 sub-tabs, advertisements, subscription plans, success stories, support, reports, settings, privacy policy)

Each scope traced: every button/clickable's `onPressed`/`onTap`, form validation, API call + response parsing + error handling, `mounted`/dispose lifecycle safety, navigation correctness, and UI overflow risk.

Additionally, `flutter analyze` was run against the full project.

---

## 2. Screen & Control Inventory (totals)

| Area | Screens/files inspected | Interactive controls inventoried (approx.) |
|---|---|---|
| Auth | 6 (5 screens + AuthGate) | ~30 |
| User | 14 | 150+ |
| Mentor + Advertiser | 8 | ~45 static + dynamic per-row |
| Admin part 1 | 10 | 90+ |
| Admin part 2 | 8 (incl. 4 master-data sub-tabs) | 90+ |
| **Total** | **~46 screens/files** | **~400+ interactive controls** |

---

## 3. `flutter analyze` results

- **Errors: 12** — all in `test/` files only (`test\widget\premium_select_field_test.dart`, `test\widget\user_design_system_test.dart`, `test\widget_test.dart`), caused by an outdated/incompatible Flutter test API (`TestFlutterView.setPhysicalSize`/`setDevicePixelRatio` no longer exist) and `test\widget_test.dart` referencing a non-existent `package:vedicvivah/main.dart` / `MyApp`. **No errors in `lib/` application code.**
- **Warnings: 10**, notably:
  - 6× `unawaited_return_in_try_block` in `lib\core\api\api_client.dart` (lines 54, 140, 224, 305, 369, 434) — a `Future` is returned from inside a `try` block without `await`. This means if that inner future throws asynchronously, the exception **will not** be caught by the surrounding `try/catch` (since the `try` block "finished" synchronously once the un-awaited future was returned), resulting in an unhandled future rejection rather than the intended error-handling path. This affects every API call path in the app (GET/POST/PUT/DELETE/multipart) and is the single highest-value structural fix.
  - `_mentorName` field unused — `lib\features\mentor\presentation\pages\dashboard\mentor_dashboard_screen.dart:31`
  - `requests` local variable computed but unused — `lib\features\mentor\presentation\pages\dashboard\mentor_dashboard_screen.dart:136` (suggests fetched data is silently discarded — see also MENTOR dashboard note below)
  - `_videoFailed` field unused — `lib\features\user\presentation\pages\user_workspace_screen.dart:4172`
  - Unused import in `user_contacts_mentor_screen.dart:3`
- 274 "info"-level notices, almost all the same deprecation notice (`package:flutter/material.dart` deprecated in favor of `package:material_ui/material_ui.dart` per this SDK's channel) — cosmetic, not a functional defect, affects every file importing Material.

---

## 4. Confirmed Bugs (all severities, consolidated)

### Critical

**BUG-001 (was ADMIN-B-001) — Support screen: setState/controller-after-dispose crash**
- Screen/Module: Admin → Support
- File: `lib/features/admin/presentation/pages/support/admin_support_screen.dart`, `_sendReply` (lines 67–95) and `_load` (lines 42–65)
- Issue: After `await apiClient.post(...)` succeeds, the code calls `controller.clear()` (a disposed-on-unmount `TextEditingController`) and `await _load()` with **no `mounted` guard**. `_load()` itself also starts with an unconditional `setState(...)` with no `mounted` check — unlike every sibling loader elsewhere in the admin module.
- Repro: Open a ticket → type a reply → tap Reply → immediately navigate back before the POST resolves → continuation fires on disposed State/controller.
- Expected: No-op after dispose. Actual: `FlutterError`/`used after being disposed` crash.
- Severity: **Critical**
- Fix: add `if (!mounted) return;` right after the POST succeeds in `_sendReply`, and as the first line of `_load()`.

**BUG-002 (was MENTOR-001) — Mentor "My Members" Share dialog: setState-after-dispose crash**
- Screen/Module: Mentor → My Members → Share dialog
- File: `lib/features/mentor/presentation/pages/my_members/mentor_my_members_screen.dart`, lines 117–188
- Issue: The share dialog's `StatefulBuilder` fires a GET for `/mentor/colleagues` on open; its `.then`/`.catchError` calls `setDialogState(() {})`. Tapping Cancel (line 162) pops the dialog immediately with no cancellation of the in-flight request.
- Repro: Tap Share → dialog opens → tap Cancel before the colleagues list returns → the deferred response callback calls `setDialogState` on an already-disposed dialog element.
- Expected: No-op after dismissal. Actual: `setState() called after dispose()`.
- Severity: **Critical**
- Fix: track a local "dialog open" flag set false on dismissal; guard every `setDialogState` call with it.

### High

**BUG-003/004 (was AUTH-001/AUTH-002) — Missing `mounted` guard after SIM-check await in both registration flows**
- Screens: Registration (individual) and Family Registration
- Files: `lib/features/auth/presentation/screens/registration_screen.dart` (`_register()`, lines 86–93) and `lib/features/auth/presentation/screens/family_registration_screen.dart` (`_submitDetails()`, lines 119–126)
- Issue: `await DeviceSimCheck.matches(...)` (platform-channel + permission work, non-trivial duration) is followed by a mismatch-branch `setState` with **no `mounted` check**, unlike every other async branch in these same files and unlike `login_screen.dart`'s equivalent check.
- Repro: Tap Create Account / Submit → navigate back while the SIM check resolves → mismatch branch fires `setState` on a disposed State.
- Severity: **High** (×2 — same bug, two files)
- Fix: add `if (!mounted) return;` immediately after the `DeviceSimCheck.matches(...)` await, before the mismatch `setState`.

**BUG-005 (was USER-001) — Reference Contacts edit: unbounded sequential API cascade to resolve one city**
- Screen: User → Reference Contacts
- File: `lib/features/user/presentation/pages/user_contacts_mentor_screen.dart`, `edit()`, lines 97–122
- Issue: To resolve which country/state a saved reference's `cityId` belongs to, the code sequentially calls `GET /locations/states` for **every** country, then `GET /locations/cities` for **every** state returned, until it finds a match. With a non-trivial reference-data set this is dozens–hundreds of sequential round-trips.
- Repro: Tap Edit on any saved reference contact → screen freezes behind `busy=true` for the duration of the cascade (worst case: full country×state cross-product).
- Severity: **High** (performance/UX, not a crash)
- Fix: add a single backend lookup (e.g. `/locations/cities/{id}` returning parent state/country) instead of the brute-force cascade.

**BUG-006/007/008 (was ADMIN-B-002/003/004)**

- **BUG-006 — Master Data → Community tab: Retry button ignores drill-down level**
  File: `lib/features/admin/presentation/pages/master_data/community_master_data_tab.dart:368`. The error-state Retry button always calls `_loadReligions()` regardless of whether the error happened at the caste (level 1) or sub-caste (level 2) level, so retry silently reloads the wrong (unrelated) list and the actually-broken list stays stuck empty. The Locations tab already fixed this exact class of bug (commit `28e503c`, "Fix contextual retry in location master data") — the fix was not propagated here.
  Severity: **High**. Fix: dispatch Retry based on `_level`, same pattern as Locations.

- **BUG-007 — Master Data → Education & Career tab: identical Retry bug**
  File: `lib/features/admin/presentation/pages/master_data/education_career_master_data_tab.dart:418`. Same defect as BUG-006 — Retry always calls `_loadQualifications()` regardless of `_level`.
  Severity: **High**. Fix: same approach as BUG-006.

- **BUG-008 — Advertisements: missing `mounted` guard after media picker**
  File: `lib/features/admin/presentation/pages/advertisements/admin_advertisements_screen.dart`, `_uploadMedia`, lines 154–191. After `await picker.pickImage/pickVideo(...)` and `await picked.readAsBytes()` (both can span a long OS-picker interaction), the valid-size path calls `setState(() => _busySlot = slotKey);` at line 172 with **no `mounted` check**, while the invalid-size branch a few lines above correctly has one.
  Repro: Tap Upload → Photo → navigate away while the system picker is open → pick a photo → continuation resumes on disposed State → crash.
  Severity: **High**. Fix: add `if (!mounted) return;` before line 172.

### Medium

- **BUG-009 (AUTH-003)** — `AuthRoleLandingScreen` fallback branch (unrecognized role) hard-codes "Mentor Dashboard" copy, confusing a user whose role string doesn't match any of the 4 known roles. File: `lib/features/auth/presentation/screens/auth_role_landing_screen.dart:89–124`. Fix: role-agnostic fallback copy or an "unsupported role" screen.
- **BUG-010 (USER-002)** — Reference Contacts `save()`/`remove()` catch blocks call `setState` without `mounted` checks (only `finally` has one, or none at all in `remove()`). File: `user_contacts_mentor_screen.dart`, lines ~96, 124. Fix: add `if (mounted)` to both catch blocks.
- **BUG-011 (USER-003)** — Payment checkout WebView's cancelled-payment navigation callback calls `Navigator.of(context).pop(false)` with no `mounted` check (unlike the success path). File: `lib/features/user/presentation/pages/payment_checkout_screen.dart:51`. Fix: add `if (!mounted) return;`.
- **BUG-012 (MENTOR-002)** — My Members Share dialog's "Share" button has no busy/loading guard, allowing duplicate POSTs on rapid double-tap. File: `mentor_my_members_screen.dart`, lines 163–184. Fix: add a `sharing` flag disabling the button while in flight.
- **BUG-013 (ADMIN-A-001)** — Admin Dashboard: `setState` after `showDialog` await (email-change confirm) has no `mounted` check; can crash if a push-notification tap disposes the Dashboard screen while the dialog is open. File: `admin_dashboard_screen.dart:95–112`. Fix: add `if (!mounted) return;` after the dialog await.
- **BUG-014 (ADMIN-A-002)** — Admin Members: deleting a member mutates the list locally instead of re-fetching, desyncing `_totalCount`/pagination from the server's actual state. File: `admin_members_screen.dart:399–412`. Fix: call `_load()` after a successful delete (as `AdminMentorManagementScreen` already does).
- **BUG-015 (ADMIN-A-003)** — Admin Members & Mentor Management: no per-row busy guard on activate/deactivate/delete/visibility actions, allowing duplicate concurrent requests via rapid repeat taps (each going through its own confirm dialog). Files: `admin_members_screen.dart` (276–412), `admin_mentor_management_screen.dart` (175–267). Fix: track a per-item busy id/set, disable the row's controls while pending.
- **BUG-016 (ADMIN-B-005)** — Advertisements `_renew`: confirm-dialog continuation checks `confirmed != true` but not `mounted` before `setState`, unlike the sibling `_promptDelete` which checks both. File: `admin_advertisements_screen.dart:275`. Fix: change to `if (confirmed != true || !mounted) return;`.
- **BUG-017 (ADMIN-B-006)** — Master Data → Locations tab hides the entire list while `_loading`, unlike the other 3 master-data tabs which keep showing stale rows during reload — combined with BUG-018's lack of debounce, this causes visible list-blanking flicker on every keystroke of city search. File: `locations_master_data_tab.dart:416`. Fix: always render current rows; reserve the loading flag for an empty-state spinner only (match Community tab's pattern).
- **BUG-018 (ADMIN-B-007)** — Master Data → Locations tab: city search is server-side with **no debounce and no request-sequencing**, so fast typing fires overlapping requests and an out-of-order (stale) response can overwrite a newer, more specific search's results. File: `locations_master_data_tab.dart`, `_onCitySearchChanged` lines 306–308. Fix: debounce (~300ms) and/or tag requests with a sequence number, discarding stale responses.

### Low

- **BUG-019 (MENTOR-003)** — Shared Profiles "Revoke share" has no per-item in-flight guard; rapid double-tap can issue two DELETE calls for the same share id. File: `mentor_shared_profiles_screen.dart`, lines 85–109, 177–181. Fix: track a `Set` of in-flight ids (pattern already used elsewhere in the same module as `_deleting`).

---

## 5. Potential Risks (code smells — not confirmed to manifest; flagged for awareness, not counted as confirmed bugs)

**Auth**
- `ForgotPasswordScreen._run` mutates `_error` outside `setState`, relying on the `finally` block's unconditional `setState` to force the rebuild — fragile if that `finally` is ever refactored.
- `AuthSession.fromJson` uses `json['field'].toString()` — a missing backend field becomes the literal string `"null"` instead of a clear parse error.
- Unguarded `_candidateRelation!` in family registration — currently unreachable given step-gating, but no local defensive check.
- Raw `FormatException` text (e.g. from a bad date field) can reach the UI verbatim as a user-facing error message.
- `AuthValidation.password` has no maximum length, while `ForceChangePasswordScreen` enforces 8–128 locally — inconsistent client-side validation.

**User**
- Dashboard's 45-second auto-refresh timer and workspace tab network activity keep running in the background while the user is on a different tab (an explicit, commented `IndexedStack` trade-off, not an oversight) — elevated battery/data cost on long sessions.
- Photo upload 6-photo cap is checked only before the async picker, not re-checked right before the POST (low risk given the UI already disables the Add tile while busy).
- Ad "isShowingVideo" impression classification can count the video-loading-spinner window as a video impression (analytics accuracy only).
- Chat realtime service was specifically checked for listener/connection leaks — found clean.

**Mentor / Advertiser**
- Shared Profiles pagination arithmetic assumes a page size that may not match the backend's actual default, risking duplicate rows if they differ (could not confirm from this repo alone).
- Request Members search has no request-id guard against out-of-order debounced responses (low likelihood given the 300ms debounce).
- Dropdown in My Members uses raw `userId` as item value with no defensive de-dup/null filtering — a backend anomaly could trigger Flutter's "duplicate dropdown value" assertion crash.
- Date formatting inconsistency: some screens call `.toLocal()` on parsed dates, others don't — can show the wrong calendar day near midnight outside UTC.
- Advertiser dashboard does an unguarded `as Map` cast (caught by surrounding try/catch, so not a crash, but produces a generic error rather than a meaningful empty state).
- Several lists render via `...list.map(...)` into a non-virtualizing `Column`/`ListView` rather than `ListView.builder` — fine at small scale, a performance risk as lists grow.
- Advertiser realtime "join campaign" group call has a narrow, self-mitigated ordering race with campaign-id loading.
- Neither Mentor nor Advertiser shell wraps its Scaffold in `PopScope`/`WillPopScope` — system back pops the shell directly rather than returning to the first tab; may be intentional, worth confirming with the team.
- `_mentorName` field and `requests` local variable in `mentor_dashboard_screen.dart` are computed/assigned but never used (flagged by `flutter analyze`) — possible sign of incomplete/dead logic worth a quick look.

**Admin**
- `admin_members_screen.dart`'s mentor-assignment sheet uses `_mentors.firstWhere(...)` with no `orElse` — currently unreachable due to UI guarding, but a latent `StateError` crash point if that guarding is ever relaxed.
- Mentor Management's "toggle active" PUT omits location fields (`countryId`/`stateId`/`cityId`) that the edit form treats as mandatory on every PUT to the same endpoint — worth backend confirmation on whether partial PUTs preserve unspecified fields, or risk silently clearing a mentor's stored location.
- Several `_load()` calls triggered by filter-chip taps (Members role filter, etc.) have no request-sequencing token, so a slow earlier response can overwrite a newer filter's results if it resolves out of order.
- Deleting the last item on a non-first page (Members) can leave the pager showing a page number that's now out of range, with no auto step-back.
- Advertisements screen's `unawaited(_realtime!.connect())` has no `.catchError`, risking an unhandled-future-rejection warning if the SignalR connection fails.
- Several destructive/toggle actions elsewhere (Success Stories, Subscription Plans, Privacy Policy's Publish button) rely on their confirm dialog alone with no visible busy state, unlike comparable actions elsewhere in Admin that do show one.
- `admin_location_item.dart` defines an `AdminLocationItem` model that nothing in the codebase references (verified via grep) — likely orphaned from an earlier refactor.
- Education & Career tab shows its loading spinner even when the current level's list already has stale data to show (cosmetic only).

---

## 6. Summary Tally

| Severity | Count |
|---|---|
| Critical | 2 |
| High | 6 |
| Medium | 10 |
| Low | 1 |
| **Confirmed bugs total** | **19** |
| Potential risks (unconfirmed) | 26 |

**Dominant bug pattern across the whole app:** missing `mounted` checks after an `await` (dialogs, pickers, network calls) before touching `setState`/`Navigator`/a disposed controller — found independently in Auth, User, Mentor, and Admin modules. This is the single most repeated defect class and the best candidate for a systematic sweep/lint rule (e.g. enabling the `use_build_context_synchronously` and a custom `mounted`-before-setState lint) rather than one-off patches.

**Second most notable pattern:** the "contextual retry" bug class (Retry button reloading the wrong drill-down level) was already fixed in the Locations master-data tab (recent commit `28e503c`) but not propagated to the Community and Education & Career tabs that share the same drill-down pattern — these are the two highest-confidence, easiest-to-fix High-severity bugs in this report.

**No critical/crash-class issues were found** in the core `ApiClient`, `SessionStore`, auth repository, or routing/navigation infrastructure itself — the confirmed Critical/High bugs are all in individual screen-level async/lifecycle handling, not shared infrastructure (aside from the `api_client.dart` unawaited-future-in-try-block warnings noted in §3, which is a structural issue worth fixing once, centrally).

---

## 7. Recommended Fix Order

1. **BUG-001, BUG-002** (Critical crashes) — Support reply, Mentor Share dialog.
2. **api_client.dart unawaited-future-in-try-block** (6 occurrences) — fixes error handling for every API call path at once.
3. **BUG-003/004, BUG-008** (High, missing `mounted` guards) — registration SIM-check, advertisement media picker.
4. **BUG-006, BUG-007** (High, broken Retry) — propagate the Locations tab's fix to Community and Education & Career tabs.
5. **BUG-005** (High, performance) — reference-contact city-resolution cascade.
6. Remaining Medium bugs (BUG-009 through BUG-018) — mostly additional `mounted` guards, one pagination-consistency fix, one debounce addition.
7. **BUG-019** (Low) and the Potential Risks list — opportunistic cleanup, no urgency.

---

*This report reflects static analysis only, as instructed. No source files, business logic, UI, or API contracts were modified. Awaiting explicit approval before any fix is implemented.*
