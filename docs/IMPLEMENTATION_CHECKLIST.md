## Architecture stage complete

- [x] Verify backend repository and source branch.
- [x] Verify frontend repository and source branch.
- [x] Verify Flutter target repository and create isolated target branch.
- [x] Record current web routes and role ownership.
- [x] Document observed backend API routes and access requirements.
- [x] Create feature-first Flutter folder placeholders.

## Before feature implementation

- [ ] Inspect remaining backend Application command/query handlers and DTO definitions for each feature.
- [ ] Inspect full React page behavior and nested tabs for each feature.
- [ ] Confirm Flutter SDK/Dart version, app package metadata and current toolchain.
- [ ] Agree state-management and navigation packages before adding dependencies.
- [ ] Implement API client/auth/session against the actual backend contracts.
- [ ] Implement parity in small, testable feature slices; do not introduce new product behavior.

## Admin — MAUI source verification pass (first 5 pages)

The Admin Dashboard, Pending Reviews, Members, Activity Log and Reports screens were previously
implemented against the React web frontend (see docs/ADMIN_FLUTTER_IMPLEMENTATION_AUDIT.md). This
pass re-verified each one against the actual .NET MAUI source
(E:\VedicVivah-B\VedicVivah-APP\VedicVivah-APP), which is the authoritative source per current
project instructions, and fixed every discrepancy found:

- [x] Dashboard (`admin_dashboard_screen.dart`) vs `AdminDashboardPage.xaml.cs` / `AdminDashboardService.cs` / `AdminReviewService.cs`: added the missing `status=Pending` query param on the review-queue call, sorted the queue oldest-first (MAUI does; Flutter relied on API order), humanized activity action labels (MAUI's `HumanizeAction` named mappings + PascalCase fallback), added the confirm dialog before approving/rejecting an email change (MAUI has one; Flutter acted immediately), matched MAUI's exact hero subtitle copy.
- [x] Pending Reviews (`pending_requests_screen.dart`, `profile_review_detail_screen.dart`) vs `AdminPendingReviewsPage.xaml.cs` / `AdminReviewService.cs` / `RequestChangesPopup.cs`: already close to parity (status filter, oldest/newest sort, 5/1000-char reason validation, same 4 quick-reason chips all matched); fixed one success-message text mismatch to match MAUI exactly.
- [x] Members (`admin_members_screen.dart`) vs `AdminUsersPage.xaml.cs` / `AdminUsersService.cs` / `AdminManagementServices.cs`: **added two actions that existed in MAUI but were missing in Flutter** — Delete User (`DELETE /admin/users/{userId}`, destructive confirm) and profile Visibility toggle (`PUT /admin/profiles/{userId}/visibility`). Note: an earlier audit note said not to add a delete control because the React web page doesn't expose one — the MAUI app does have it, and MAUI is the authoritative source per current instructions, so it was added here. Mentor assignment/removal routes already matched MAUI exactly.
- [x] Activity Log (`admin_activity_log_screen.dart`) vs `AdminActivitiesPage.xaml.cs`: already at parity (humanize rules, sensitive-key filtering list, search fields, filters). Known minor gap left as-is: MAUI renders timestamps converted to IST explicitly; Flutter uses device-local time. Not fixed in this pass (would need a timezone dependency) — flagged for a follow-up.
- [x] Reports (`admin_reports_screen.dart`) vs `AdminReportsPage.xaml.cs` / `ReportService.cs`: endpoint and fields already matched; added the missing newest-first sort (`OrderByDescending(CreatedAtUtc)` in MAUI, previously unsorted in Flutter).

Unresolved/ambiguous items from this pass (do not guess-fill):
- IST-specific timestamp formatting on the Activity Log detail sheet (see above).
- Whether admin accounts can be deactivated via the MAUI app's `ToggleMemberActiveAsync` — Flutter's pre-existing code disables that action for `roleName == 'Admin'`, but nothing in the read MAUI source confirms or denies this restriction; left unchanged since it could be a backend-enforced rule outside the pages read.