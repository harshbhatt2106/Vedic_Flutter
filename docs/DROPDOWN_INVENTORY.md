# VedicVivah Flutter — Dropdown Inventory

Branch inspected: `flutter-development`  
Repository: `harshbhatt2106/Vedic_Flutter`

## Inspection scope

- Enumerated all 75 Dart files in the branch tree.
- Inspected the 38 application page/shell files and searched the UI source for dropdown, menu, searchable picker, chip, radio, checkbox and selection-sheet patterns.
- Inspected dropdown implementations and option-loading / parent-child handlers in affected screens before changing UI.
- Existing APIs, option sources and dependent-selection handlers remain the source of truth.

## Identified dropdown inventory

Counts distinguish source call sites from the fields those builders can render. Dynamic field counts are based on current screen definitions; not every optional field is necessarily visible in every user session.

| Page / workflow | Existing implementation | Dropdown fields / call sites | Type |
|---|---|---:|---|
| Admin → Members | `_filter()` plus mentor assignment field | 4 filters + 1 assignment; 2 call sites | Standard selection |
| Admin → Mentor management | Status `DropdownButtonFormField` | 1 field; 1 call site | Standard selection |
| Admin → Add/Edit mentor | Reused `_locationDropdown()` for Country, State, City | 3 fields; 1 call site | Cascading selection |
| Admin → Activity log | Reused `_filter()` for activity type, action, entity type and date range | 4 fields; 1 call site | Standard selection |
| User → Profile / Biodata editor | Choice dropdown builder for gender, disability status, marital status and residence type; ID-based master-data selector for 15 keys | 19 fields; 2 call sites | Standard + searchable/master-data selection |
| User → Find matches | `filterField()`: 11 ID-backed fields, mother tongue, preferred gender and marital status | 14 fields; 3 call sites | Standard + cascading filters |
| User → Partner preferences | `prefField()`: 11 ID-backed fields and mother tongue; separate preferred marital-status field | 13 fields; 3 call sites | Standard + cascading preferences |
| User → Find matches / profile actions | Block profile reason selector | 1 field; 1 call site | Compact selection |
| User → Reference contacts | Country, State and City selectors | 3 fields; 3 call sites | Cascading selection |
| **Total** | **17 source call sites** | **63 potential rendered fields** | |

## Cascading relationships

| Screen / workflow | Parent → child relationships |
|---|---|
| User profile editor — community | Religion → Caste → Sub-caste |
| User profile editor — education | Education field → Course |
| User profile editor — career | Occupation → Profession |
| User profile editor — residence | Country → State → City |
| User profile editor — birth location | Birth country → Birth state → Birth city |
| User Find matches filters | Religion → Caste → Sub-caste; Education field → Course; Occupation → Profession; Country → State → City |
| User Partner preferences | Religion → Caste → Sub-caste; Education field → Course; Occupation → Profession; Country → State → City |
| Admin mentor form | Country → State → City |
| User reference contacts | Country → State → City |

- 5 distinct relationship families.
- 15 screen/workflow instances of those chains.
- 24 parent-to-child edges across those instances.

## Related selection patterns (not counted as dropdowns)

- Admin → Success stories: two searchable member suggestion pickers (husband and wife). They are text-entry fields with inline suggestions; a typed, unlinked name is currently allowed. Preserve that behaviour.
- Admin → Pending requests and Mentor requests: ChoiceChip-based status/filter selection.
- User account/privacy and policy acceptance: radio and checkbox controls.
- User → Reference contacts: PopupMenuButton is an Edit/Delete action menu, not a value-selection field.
- Admin → Master data: Locations, Community, Lifestyle and Education/Career use hierarchical list/drill-down navigation (for example Country → State → City and Religion → Caste → Sub-caste); these are not dropdown widgets. Preserve their list-management workflows.
- No existing multi-select dropdown implementation was found in the inspected UI. Existing checkboxes/chips are not to be converted into multi-select dropdowns without a product requirement.

## Pages inspected with no dropdown widget found

Auth: AuthGate, role landing, login, registration, forgot password and public landing.  
Admin: dashboard, admin profile, reports, settings, support, subscription plans, privacy policy, pending requests, profile review detail, mentor requests, master-data tab host and the Lifestyle / Community / Education-Career / Locations master-data views (the latter include hierarchical list navigation noted above).  
User: dashboard, interests, tools, photos, account & privacy and shell.  
Mentor: dashboard and shell.

These pages remain in scope for regression checks because shared components or nested sheets can be reached from them.

## UI-only implementation boundary

Allowed: field presentation, selection overlay presentation, local search presentation, loading/empty/error/disabled visuals and dismissal/keyboard/scroll ergonomics.

Not allowed: API paths or payloads, option sources, identifiers, dependent relationship rules, selected-value mapping, validation, persistence, submission behaviour, navigation, roles or permissions.
