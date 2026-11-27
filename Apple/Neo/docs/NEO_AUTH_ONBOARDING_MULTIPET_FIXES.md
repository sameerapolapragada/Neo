# Neo authentication, onboarding, and multi-pet fixes

Date: 26 November 2026.  
This is an implementation note for the four reported flows. It does not replace `NEO_SUPABASE_ARCHITECTURE_AUDIT.md`.

Runtime behavior on a device or simulator is **NOT VERIFIED**. This machine has Command Line Tools only (`xcode-select -p` is `/Library/Developer/CommandLineTools`). No `xcodebuild` was run. Tests were written and not executed.

Hosted Auth settings were **not changed**. Local `Apple/Neo/Supabase/config.toml` still has `enable_confirmations = false` and must not be pushed. That file does not control the hosted project.

## 1. Root causes

### Email confirmation

**VERIFIED SOURCE.** `SupabaseAuthService.signUp` already enters the app when Auth returns `.session`. When Auth returns `.user` without a session, `AppModel.submitAuth` set the gate to `confirmEmail`. `SignInView` then told the person to open the email link. The callback `com.neo.petcompanion://auth/callback` is registered in `Info.plist`, but a confirmation email whose redirect is not on the hosted allow-list opens a host that does not resolve. The app treated “no session” as a confirmation step instead of a failed sign-in.

Whether the hosted project currently requires confirmation is **NOT VERIFIED**. It was not read or changed in this task.

### Onboarding

**VERIFIED SOURCE.** There was no onboarding flow. After any successful session, `enter` set `gate` to `ready` and showed the four tabs immediately. `PetLibrary.refresh` set `isLoading` only while the list was empty, then always cleared it. A failed request left `pets` empty and `loadError` set, and Home treated that empty list as “add your first pet.” A brand-new account and a failed load looked the same.

### Pet creation

**VERIFIED SOURCE.** Save already upserts `companion_pets` with the signed-in `ownerId`, calls `PetLibrary.noteSaved`, and selects that pet. `EditPetProfileView` then dismissed with no confirmation. The first pet and an additional pet used the same dismiss. Photo upload runs before the upsert and uses the form’s existing pet id, so a failed upload did not insert a row, but the screen did not explain the partial step.

### Multi-pet switching

**VERIFIED SOURCE.** `NeoPetSwitcher` and `PetLibrary` already shared one selected pet, stored at `neo.activePet.{owner uuid}`. The selector opened its list only when the account had two or more pets. With one pet, the pill was not a control, so Add Another Pet was not available from it.

## 2. What was already in place

- Email and password Auth through the Supabase client. Password recovery uses `resetPasswordForEmail` and `com.neo.petcompanion://auth/callback`.
- `PetLibrary` as the shared pet list and selected pet. Moments, Timeline, and Profile already reload from `library.activePet`.
- `noteSaved` inserts or replaces a pet and selects it. `noteDeleted` falls back to another pet or clears the selection.
- Direct client deletes of pets are not the supported path. Pet deletion still goes through the Edge Function.
- No public profile table. No new table was added.

## 3. Changes implemented

### Authentication

- A signup response with an owner id and `needsEmailConfirmation == false` is the only path into the app. It does not call `signIn` again.
- A signup response with no session, or with confirmation still required, stays on the signed-out screen and sets `AuthErrorMessage.sessionMissingAfterSignUp`. The account is not treated as signed in.
- The confirmation-email gate and the “check your email” registration message are removed.
- Repeated taps are ignored while a signup or sign-in request is in flight.
- Invalid email, short password, duplicate account, rate limit, and network failures still surface as errors. Passwords are not written to UserDefaults.
- Password recovery is unchanged.

### Routing

`AuthenticatedExperience` chooses one destination from `PetLibrary.route`:

| State | Destination |
|---|---|
| Session restore in progress | Existing launching progress view |
| Signed out | Existing welcome, registration, and sign-in screen |
| Signed in, pet list still loading, no pets yet | “Loading your pets” |
| Signed in, pet list failed, no pets | Error and Retry. Not pet creation |
| Signed in, loaded, no pets, onboarding not completed for this account | Welcome, Moments and Paw Check, then Add Pet |
| Signed in, loaded, no pets, onboarding already completed | Add Your Pet, without replaying the welcome |
| First pet just created | “Welcome, {name}!” and Continue |
| One or more pets | Home, with the stored pet or the newest pet |

The completion flag is `neo.onboarding.completed.{owner uuid}`. It is set when a loaded account already has pets, or when the person taps Continue after the first pet. It is not a single global flag. The pet list remains the source of truth for whether Home can open.

### Pet creation

- Save shows “Saving…” and ignores another tap while `isSaving` is true.
- The insert still uses the authenticated owner id and the same pet id for the life of the form.
- A failed insert or a failed photo upload leaves the draft on the form, does not set success, and does not insert a second pet on retry.
- The first pet, for an account that has not finished onboarding, shows “Welcome, {name}!” and “{name}'s profile is ready. Start capturing your life together.” Continue opens Home with that pet selected.
- Another new pet selects that pet, dismisses the form, and shows “{name} is ready.” Editing an existing pet does not show that notice.

### Pet switcher

The existing `NeoPetSwitcher` is still the only selector. It is on Home, Moments, Timeline, and Profile. With one or more pets it opens the sheet. The sheet lists every pet for the account, the photo or monogram, the breed when one is stored otherwise the species, a checkmark on the selected pet, and Add Another Pet. There is no maximum of two. Zero pets still offers Add Your Pet from the empty states.

Selecting a pet updates `PetLibrary`, writes `neo.activePet.{owner uuid}`, and the tabs reload that id. Moments and Timeline clear the previous pet’s rows when the id changes, before the next request returns. Profile clears the photo and the week counts the same way. An open Paw Check, weight, or moment form still keeps the pet it was opened for.

## 4. Files modified

- `Neo/App/AppModel.swift`
- `Neo/App/RootView.swift`
- `Neo/Features/Auth/SignInView.swift`
- `Neo/Core/Services/RepositoryError.swift`
- `Neo/Features/Pets/PetLibrary.swift`
- `Neo/Features/Pets/EditPetProfileView.swift`
- `Neo/Features/Pets/EditPetProfileViewModel.swift`
- `Neo/Features/Pets/PetProfileView.swift`
- `Neo/Features/Pets/PetProfileViewModel.swift`
- `Neo/Features/Home/HomeView.swift`
- `Neo/Features/Moments/MomentViews.swift`
- `Neo/Features/Moments/MomentViewModels.swift`
- `Neo/Features/Timeline/TimelineViews.swift`
- `Neo/Features/Timeline/MemoryViewModels.swift`
- `Neo/Core/Components/NeoPetSwitcher.swift`
- `Neo/Features/Onboarding/OnboardingCompletion.swift` (new)
- `Neo/Features/Onboarding/OnboardingView.swift` (new)
- `Neo/Features/Onboarding/AuthenticatedExperience.swift` (new)
- `NeoTests/AuthOnboardingRoutingTests.swift` (new)

No migration, RLS policy, storage policy, or Edge Function was edited.

## 5. Authentication routing

1. Launch restores `client.auth.session`. The launching gate stays up until that finishes.
2. No session shows sign-in and account creation.
3. Sign-in with a valid session calls `enter` once.
4. Create Account with a session calls `enter` once and does not sign in a second time.
5. Create Account without a session stays on the form with the configuration error.
6. Password reset still sends the email and keeps the recovery callback. Choosing a new password still uses `chooseNewPassword`.
7. Sign-out still clears the in-memory library and that account’s selected pet id.

## 6. Onboarding routing

New accounts with an empty pet list see Welcome, then Moments and Paw Check, then the existing Add Pet form. Leaving that flow before a pet exists shows it again after restart, sign-out, or sign-in. An account that already has pets goes to Home and the completion flag is set, including after reinstall, because the flag is only a local hint and the remote list decides. Deleting the last pet after onboarding shows Add Your Pet, not the welcome slides. A failed pet list shows Retry.

## 7. Pet creation success

Validation runs first. Save is disabled while the request runs. The row is the upsert of one id. `noteSaved(created: true)` selects it and stores the id. The first pet shows the named welcome screen. Continue marks onboarding complete for that account and opens Home. An additional pet dismisses back to the tab that opened the form and shows the short ready notice. A database or photo error stays on the form with the typed values.

Profile photo upload and the pet insert are still two steps. The upload uses the form’s pet id. If the upload fails, `upsert` is not called. Retry uses that same id.

## 8. Multi-pet selection

`PetLibrary.activePet` is the only selected pet. Tabs do not keep their own selection. The stored key remains `neo.activePet.{owner uuid}`. An unknown stored id falls back to the newest pet. Deleting the selected pet selects another of that account’s pets. Deleting the last pet clears the key and shows the no-pet route. Sign-out still clears the in-memory library and that account’s selected id. A pet whose `ownerId` does not match the library is ignored.

## 9. Database verification

**VERIFIED LIVE** on 26 November 2026, read-only:

- `companion_pets.id` is the primary key.
- `companion_pets.owner_id` references `auth.users(id)` on delete cascade.
- The only unique constraint that includes `owner_id` is `UNIQUE (id, owner_id)`. That supports the composite child foreign keys. It does not limit an account to one pet.
- There is no unique constraint on `owner_id` alone (`pet_owner_unique` is false).

**VERIFIED SOURCE**, unchanged by this task: child moments, media, tags, Paw Checks, and weight entries use the pet id and the same owner id. The pets select policy is `owner_id = auth.uid()`, so one account can read all of its own pets and not another account’s rows. No membership table was added.

## Hosted Auth change that is still required

This task did not modify hosted Auth. Until confirmation is turned off, Create Account will not receive a session, and Neo will show the configuration error instead of entering onboarding.

In the Supabase dashboard for project `hsfbuaefataujdzglexm`:

1. Open Authentication → Sign In / Providers → Email.
2. Turn **Confirm email** off.
3. Do not change Apple, Google, or anonymous providers as part of this fix.
4. Open Authentication → URL Configuration.
5. Add this exact redirect URL if it is not already listed: `com.neo.petcompanion://auth/callback`.
6. Leave the app’s URL scheme `com.neo.petcompanion` in place. Password recovery still depends on it.

Do not run `supabase config push`. The local file’s loopback site URL and disabled confirmation are not the hosted configuration.

Approval is required before anyone changes that hosted email setting. The client change is already safe either way: a session enters the app, and a missing session does not.

## Tests and how to run them

`NeoTests/AuthOnboardingRoutingTests.swift` covers session signup, missing session, sign-in, duplicate and network signup errors, a second signup tap, password reset staying signed out, passwords not landing in UserDefaults, the route matrix, failed inventory, onboarding restart, first-pet welcome, an additional pet, failed insert, failed photo upload, one and three pets, selection fallback, account-scoped onboarding keys, clearing the previous moment list, and an in-memory owner filter.

These tests did not run.

When full Xcode is available, from `Apple/Neo`:

```sh
xcodebuild -scheme Neo -destination 'platform=iOS Simulator,name=iPhone 16' test -only-testing:NeoTests/AuthOnboardingRoutingTests
```

Cross-account requests against the hosted project were not sent. The in-memory repository test checks that one owner’s list does not return another owner’s pet. Hosted RLS was not weakened and was not penetration-tested. That check remains **NOT VERIFIED** at runtime.
