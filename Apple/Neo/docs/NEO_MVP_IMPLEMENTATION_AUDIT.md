# Neo MVP implementation audit

Audit date: 22 November 2026.  
Scope: native SwiftUI app in `Apple/Neo`.  
Method: source inspection of the working tree, git state, and toolchain check. No application source was changed.

This audit did **not** compile the app, run unit tests, launch a simulator, or exercise flows on a device. Visual match to the reference screenshots is **NOT VERIFIED**.

## 1. Executive summary

The essential pet, moment, Paw Check, weight, and timeline data paths exist in source and are wired to Supabase. The four redesigned tabs also exist in the **uncommitted working tree**. They are not in `HEAD` (`45f4e14`), so they are not in any build created from that commit.

The essential MVP is **not verified as complete**. Care reminders, health records, nutrition, and family sharing are intentionally not implemented. The project was not built or tested in this audit.

| Question | Verdict |
|---|---|
| Ready for a new external TestFlight of this redesign | No |
| Ready for public App Store release | No |

Major blockers:

1. The redesign has never been compiled or run.
2. The redesign is uncommitted, so the current git revision does not contain it.
3. No device or simulator pass exists for the four new screens.
4. Care reminders are a labeled “Soon” control, not a feature.

## 2. Architecture actually present

| Area | What the code does |
|---|---|
| Entry | `Neo/NeoApp.swift` — `@main` `NeoApp`, `RootView`, auth URL handler, notification delegate |
| Gate | `AppModel.Gate` in `Neo/App/AppModel.swift`: configuration, rejected service-role key, signed out, confirm email, reset password, ready |
| Navigation | `MainTabView` in `Neo/App/RootView.swift`. `TabView` plus a custom `NeoFloatingTabBar`. Default `NeoSection.home` |
| State | `@Observable` view models. Shared `PetLibrary`, `MomentBoard`, `ActivePetStore` (`UserDefaults`) |
| Pets | `Pet` in `Neo/Core/Models/Pet.swift`. Repository `SupabasePetRepository` |
| Moments | `PetMoment`, categories Daily / Adventure / Milestone, tags in `MomentTag.swift`. Table path `companion_moments` |
| Paw Check | `PawCheck` in `Neo/Core/Models/PawCheck.swift`. `PawCheckView` in `PetCareViews.swift` |
| Weight | `WeightEntry`, `WeightLog`, `WeightConversion` in `WeightLog.swift`. `WeightTrackerView` |
| Timeline | Derived in `TimelineAssembly.swift`. Not a second database |
| Reminders | Little Moment local notifications only. No care-reminder model |
| Auth | Supabase email session. Anon key only. `SupabaseKeyGuard` rejects `sb_secret` and `service_role` |
| Photos | JPEG upload, signed display URLs, `NSPhotoLibraryUsageDescription` |
| Errors | `RepositoryError` and `RepositoryErrorMapping`. Logs use `privacy: .private` |
| Tests | 15 XCTest files under `NeoTests`. No UI-test target |

Deployment target is iOS 17.0. Bundle ID `com.neo.petcompanion`. Marketing version 1.0. Interface style is forced to Light in `Apple/Neo/Info.plist`.

`Apple/Neo/docs/database-architecture.md` does not mention `companion_paw_checks` or `companion_weight_entries`. Those tables are defined in `Supabase/migrations/20261120020000_companion_profile_wellness.sql`. This audit did not re-query the hosted database.

## 3. Feature implementation matrix

| Feature | Status | Evidence | Missing work | Priority |
|---|---|---|---|---|
| Home | PARTIAL | `HomeView` routes Add Pet, Paw Check, and the other three tabs. No hardcoded pet name in actions | Build and tap-through | P1 |
| Navigation | PARTIAL | Four tags, default `.home`, one floating bar, system tab bar hidden in source | Confirm the system bar stays hidden and content clears it on device | P1 |
| Pet Profile | PARTIAL | Identity card reads `Pet` and `PetProfileDetails`. Empty state opens create | Device check of photo, favorite, and missing fields | P1 |
| Edit Profile | PARTIAL | `EditPetProfileView` covers the listed fields and save path | Save/reload not executed here. Existing tests not run | P1 |
| Moments | PARTIAL | Hub is not a timeline feed. Header uses the selected pet | Device check | P1 |
| Add Moment | PARTIAL | Existing `CreatePetMomentView` and Supabase upsert | Create/edit/delete/restart not executed here | P1 |
| Tags | PARTIAL | Daily, Adventure, and Milestone are categories. Favorite is `isFavorite`. See All lists `MomentTag.allCases` | Filter results not executed | P2 |
| Suggestions | PARTIAL | Three cards set `MomentDraftPrefill` and do not call save | Confirm the form stays editable | P2 |
| Latest Moment | PARTIAL | `latestAdded` uses `createdAt`, with a full list when the first page is not complete | Not executed. Backdated moments depend on that extra load | P2 |
| Paw Check | PARTIAL | Date, appetite, energy, mood, observations, optional note. Copy says Neo does not decide wellness | Save/reload not executed here | P1 |
| Timeline | PARTIAL | Derived moments, Paw Checks, weights, birthday, and adoption. Filters exist. No vaccination type | Device check. No medical-event source to show | P1 |
| Weight Tracking | PARTIAL | Dated entries, lbs/kg, conversion, timeline delta | Profile card shows the undated profile weight, not the latest log | P2 |
| Care Reminders | FAIL | Card is `available: false` and labeled Soon. Week count is hardcoded `0`. No reminder table | Not an MVP data feature. Do not present it as working | P2 |
| Weekly Summary | PARTIAL | Paw Check and weight counts use the locale week from real repositories | Reminder count cannot be real. Not executed | P2 |
| Persistence | PARTIAL | Supabase repositories, owner checks, deletion functions | Restart, offline, and photo reload were not executed | P1 |

Status counts for this table: **PASS 0, PARTIAL 14, FAIL 1, NOT VERIFIED 0.**  
Build, tests, screenshots, and on-device behavior are **NOT VERIFIED** even where the status is PARTIAL.

## 4. Evidence by area

### Navigation

`MainTabView` (`RootView.swift` lines 82–174) creates one `TabView`, selects `.home`, and hides the system tab bar. Each root applies `neoTabBar`, which insets `NeoFloatingTabBar`. Pushed screens are inside each tab’s `NavigationStack`, so the inset is not on those destinations in source.

Little Moment notifications set `section = .moments`.

Not verified: safe-area overlap, whether iOS still shows a system bar, back gestures, and empty-pet tab changes.

### Home

`HomeView.swift`: logo and “Neo” wordmark, hero image `HomeHero`, “+ Add Your Pet” pushes `EditPetProfileView` with `pet: nil`. Paw Check pushes `PawCheckView` when `library.activePet` and `editing.wellness` exist; otherwise it explains that a pet is required. Moments, Timeline, and Profile set `section`. The hero dog is a bundled image, not the selected pet.

Not verified: launch, layout, contrast, or that the hero asset is in the built bundle. The imageset is untracked.

### Profile

`PetProfileView.loaded` shows the name header, `ProfileIdentityCard`, quick actions, `ProfileWeekSummary`, management rows, and delete. Edit Profile is a `NavigationLink` to `EditPetProfileView` (`accessibilityIdentifier` `editProfile`). The camera button builds `EditPetProfileViewModel`, calls `stagePhoto`, then `save`.

`ProfileIdentityText` maps unknown age, sex, weight, and breed to the specified fallback strings. Weight uses `pet.weightValue` / `weightLabel()` only. A dated log is not copied onto the card.

`refreshWeek` loads `pawChecks` and `weightEntries` and counts dates inside `Calendar.dateInterval(of: .weekOfYear)`. `reminders` is always `0` (`ProfileHome.swift`, `ProfileWeekCounts.make`).

Settings opens `AccountSettingsView`, which includes Little Moment reminder settings, Log Out, and account deletion. There is no separate units screen. Weight unit remains on Edit Profile.

Multiple pets: toolbar menu when `library.pets.count > 1`.

Empty pet copy and “Add Your Pet” are in `PetProfileView.empty`.

Not verified: photo bytes surviving restart, favorite toggle, or week counts after a new check-in.

### Edit Profile fields

`EditPetProfileView.swift` includes name, species, breed, breed identification, sex, spayed/neutered, size, age status, birthday, approximate age, adoption date, weight and unit, favorite toy, and personality. Unknown choices exist on the enums in `PetProfileDetails.swift`. Save goes through `EditPetProfileViewModel.save` and `library.noteSaved`.

`NeoTests/EditPetProfileTests.swift` and `StructuredPetDataTests.swift` cover parts of this. They were **not run**.

### Moments

`PetMomentsView` header uses the active pet name and opens `MomentRoute.create`. Tags call `MomentBrowse`. See All opens `MomentTagDirectoryView`. Suggestions are `MomentSuggestions.featured` in `MomentsHub.swift` (Mealtime / Daily / Eating, Outdoor / Adventure / Exploring, Sweet Daily Routine / Daily / no tag). The form receives `prefill` and is not saved until the existing Save action.

Latest card uses `viewModel.latestAdded`. Favorite calls `toggleFavorite`. Edit opens `CreatePetMomentView` with the moment. Delete calls `editing.momentDeletion` after confirmation. Share uses `MomentShareRendering`. Missing photos use the paw placeholder in `FeedCoverImage`.

The hub does not render `ForEach(viewModel.moments)` as a feed. The full list is `MomentsCollectionView`.

A scheduled Little Moment card can still appear above the hub when a prompt is active. That is a prompt, not a timeline.

Not verified: upload, restart, or that the newest `createdAt` is the card after a backdated save.

### Paw Check

`PawCheckView` (`PetCareViews.swift` from about line 151) lets every answer be cleared. `PawCheckViewModel.save` writes optional appetite, energy, mood, observations, and a trimmed note. Serious observations show `PawCheck.veterinarianPrompt`, which says the check-in only saves what the owner noticed. There is no health score.

One row per owner, pet, and local date is enforced in the wellness repository and migration. Unselected fields stay `nil` or an empty observation list, distinct from an explicit “Normal” or “Nothing noticed.”

Not verified: round-trip on the hosted database during this audit.

### Timeline

`TimelineAssembly.events` builds a display list from moments, Paw Checks, weight entries, and stored birthday or adoption dates that are not in the future. It does not insert those rows back into the database. `MemoryTimelineViewModel.years` remains moment-only so older moment tests still describe moments.

Filters: All, Health (weight only), Wellness (Paw Check), Moments (non-milestone), Milestones (milestone moments plus birthday and adoption). Order is newest `eventDate`, then id. Months use the calendar year and month.

Weight delta uses the previous dated entry converted into the current entry’s unit. The first entry has no delta. Profile weight is not an event.

No vaccination, medication, or reminder events exist to aggregate.

Updates: moment changes go through `MomentBoard`. Paw Check and weight reload in `loadCare` when the timeline reappears. Not executed.

### Weight

`WeightTrackerView` validates a positive number, stores the entered unit, and keeps the measurement date. `WeightConversion` converts lbs and kg with `2.2046226218`. Timeline deltas use that conversion. Invalid non-positive values are rejected in `WeightValidation` and the in-memory store.

Duplicate dates are allowed. The schema comment in prior migration work said weight entries have no unique date. This audit did not re-read the live constraint.

Profile “latest weight” is **not** the newest log. The card shows the undated profile field or “Add weight.”

### Care reminders

There is no create, edit, delete, due date, or completion model for care reminders. `ProfileQuickActionCard` for Care Reminders is disabled. Health & Care, Nutrition, and Pet Family rows are `available: false` and say “Coming soon.”

Little Moment reminders (`LittleMomentReminders.swift`) schedule local notifications with title and body that do not name a pet or a prompt. They are memory nudges, not care reminders. Permission is requested with alert and sound. There is no notification usage string in `Info.plist`; iOS local notifications do not use the photo-library style purpose string.

### Persistence and isolation

Live dependencies are built in `AppDependencies.live`. Client writes use the signed-in Supabase client. `CompanionAuthorization` refuses anonymous access, cross-owner reads, owner changes, and a moment or wellness row whose pet id does not match the pet. Direct client `DELETE` is not the supported path; deletion goes through Edge Functions that check the JWT. This audit did not call those functions.

Active pet id is stored per owner in `UserDefaults`. Records are queried with `petId` and `ownerId`. Switching pets changes `library.activePet` and reloads screens by that id in source.

A failed first load sets an error state instead of a silent empty list when `loadError` is set (`PetMomentsViewModel.presentation`, timeline `presentation`, profile `failed`). That path was not executed offline.

Photos: library permission string is present. No camera usage string. The picker uses the photo library.

Secrets: `SUPABASE_URL` and `SUPABASE_ANON_KEY` are build settings, not literals in Swift. This report does not print their values. `SupabaseKeyGuard` blocks a service-role key before the client starts.

### UI

Colors live in `NeoColor`, including the home palette. Type is `NeoFont` (serif for titles, system for controls). Light mode is forced. Dynamic Type changes the profile quick-action grid from 4 columns to 2. Several cards set `lineLimit` and `minimumScaleFactor`. VoiceOver labels exist on tabs, cards, and photo controls. Empty and error views exist for each tab.

Not verified: clipping, overlap, keyboard avoidance, small-phone layout, and screenshot comparison.

### Build and tests

- Project: `Apple/Neo/Neo.xcodeproj`
- Scheme name in the project: `Neo`
- `xcode-select -p` returned `/Library/Developer/CommandLineTools`
- Full Xcode is not selected, so an iOS Simulator build and `xcodebuild test` were not run
- No `XCUIApplication` tests exist
- Unit tests on disk include auth, pets, moments, timeline, Paw Check and weight structures, deletion, and security policy. **None were executed in this audit**

Git: `HEAD` is `45f4e14`. The Home, floating tab bar, timeline assembly, moments hub, and profile redesign files are modified or untracked. A build of `HEAD` would not contain this redesign.

## 5. Production blockers

### P0

None confirmed. This audit did not observe a crash, data loss, or a leaked service-role key. Absence of a runtime pass means a P0 could still exist.

### P1

- Redesigned app has not been compiled.
- Redesigned app is not committed, so it cannot be the TestFlight build of `45f4e14`.
- No simulator or device evidence for create pet, create moment, Paw Check, timeline, photo upload, or restart.

### P2

- Care reminders, health records, nutrition, and family sharing are visible but not functional. The labels say so. They must stay honest in the shipped UI.
- Profile weight and the dated weight log can disagree.
- `database-architecture.md` omits wellness tables.
- No UI tests. Unit tests were not run here.
- Timeline has no vaccination or other clinical events because that data does not exist.

### P3

- Decorative illustrations and hero photography were not compared with the reference.
- Forced Light mode. No separate dark palette.
- Little Moment card can appear on the new Moments hub in addition to the three suggestions.

## 6. Missing implementation tasks

### 1. Compile and smoke-test the working tree

- Description: Build the `Neo` scheme and walk all four tabs, including empty pet, one pet, photo, moment, Paw Check, weight, and timeline filters.
- Files: the uncommitted Swift files listed by `git status`.
- Dependencies: Xcode, signing, Supabase anon configuration already used by EAS.
- Priority: P1
- Complexity: Medium
- Acceptance: the app launches; each primary button opens a real screen; created records reappear after relaunch; no service-role key in the client.

### 2. Put the redesign on a commit that can be built

- Description: Commit only the app sources and tests. Do not commit secrets or `supabase/.temp`.
- Files: working tree under `Apple/Neo/Neo` and `NeoTests`.
- Dependencies: task 1, or accept committing before a green build if the team will build in the cloud next.
- Priority: P1
- Complexity: Small
- Acceptance: `HEAD` contains `HomeView`, `NeoFloatingTabBar`, `TimelineAssembly`, `MomentsHub`, and `ProfileHome`.

### 3. Run the existing unit tests on a machine with Xcode

- Description: `xcodebuild test` for scheme `Neo`. Do not change production code just to silence failures until the failures are understood.
- Files: `Apple/Neo/NeoTests`.
- Dependencies: full Xcode.
- Priority: P1
- Complexity: Small
- Acceptance: the existing suites complete and failures are recorded.

### 4. Keep non-features labeled as unavailable

- Description: Leave Care Reminders, Health & Care, Nutrition, and Pet Family non-navigating until a real model and authorization exist.
- Files: `PetProfileView.swift`, `ProfileHome.swift`.
- Dependencies: none.
- Priority: P2
- Complexity: Small
- Acceptance: those controls cannot open an empty form or invent records.

### 5. Decide what “weight” on the profile card means

- Description: Show the latest dated entry when one exists, and keep the undated profile weight labeled separately, or document that the card is only the profile field.
- Files: `ProfileIdentityText`, `PetProfileView`.
- Dependencies: weight repository already loaded for the week card.
- Priority: P2
- Complexity: Small
- Acceptance: the number on the card matches a stored field the owner can identify.

### 6. Refresh the database note

- Description: Document paw checks, weight entries, and moment tags beside the older companion tables.
- Files: `Apple/Neo/docs/database-architecture.md`.
- Dependencies: hosted schema already migrated. Confirm before editing the doc.
- Priority: P3
- Complexity: Small
- Acceptance: the doc lists every table the iOS client writes.

## 7. Recommended fix order

1. Run unit tests and a device or simulator pass of the working tree.
2. Fix only failures that block pet, moment, Paw Check, photo, or account deletion.
3. Commit the redesign.
4. Produce a new cloud build from that commit and smoke-test it on a phone.
5. Only then invite testers. Do not describe Care Reminders as available.
6. Align the profile weight label and the architecture doc after the smoke test.

## 8. Final verdict

1. Are all four screens implemented? **PARTIAL.** They exist in the working tree and are absent from `HEAD`.
2. Are all four screens connected to real data? **PARTIAL.** Actions call existing repositories and routes. Runtime was not observed.
3. Can users create and edit a pet? **PARTIAL.** The form and save path exist. This audit did not save a pet.
4. Can users create and retrieve Moments? **PARTIAL.** Create, edit, delete, favorite, and list code exist. Not executed here.
5. Can users complete and retrieve Paw Checks? **PARTIAL.** The check-in screen and repository exist. Not executed here.
6. Does the Timeline aggregate records correctly? **PARTIAL.** Source aggregation covers moments, Paw Checks, weights, and known birthday or adoption dates. Not executed. Vaccinations are not a data type.
7. Does persistence work? **PARTIAL.** Supabase ownership rules and repositories are implemented. Restart was not tested.
8. Are any critical buttons nonfunctional? **PARTIAL.** Care Reminders, Health & Care, Nutrition, and Pet Family do not navigate, by design. Other primary actions are wired and were not tapped.
9. Does the project build successfully? **NOT VERIFIED.** Command Line Tools are selected. Xcode was not run.
10. Is Neo ready for external TestFlight testing of this redesign? **FAIL.** It is not built from this source tree.
11. Is Neo ready for public App Store release? **FAIL.**
12. Five most important remaining tasks:
    1. Build and smoke-test the working tree on a real iPhone.
    2. Run the existing unit tests under full Xcode.
    3. Commit the redesign only after that pass, excluding secrets.
    4. Ship a new cloud build and repeat the smoke test on the installed build.
    5. Keep unfinished care, health, nutrition, and family rows from looking available.

## 9. What this audit did not do

- No `xcodebuild`, simulator, or device run.
- No unit or UI test execution.
- No screenshot comparison.
- No live Supabase query and no printing of keys.
- No claim that a previous TestFlight build contains these screens. That build would have to be of a commit that includes them. `HEAD` does not.
