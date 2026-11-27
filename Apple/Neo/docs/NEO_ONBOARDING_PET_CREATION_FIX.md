# First-pet onboarding navigation fix

Date: 26 November 2026.

Runtime behavior on a device or simulator is **NOT VERIFIED**. This machine has Command Line Tools only (`xcode-select -p` is `/Library/Developer/CommandLineTools`). `xcodebuild` is not available, so the new tests were not executed.

No Supabase schema, RLS, or hosted Auth setting was changed.

## Root cause

The first-pet screen is the existing `EditPetProfileView`, shown by `OnboardingView` when the page is 2. That view is not inside a `NavigationStack`.

Cancel and Save lived only in `.toolbar` items (`cancellationAction` and `confirmationAction`). SwiftUI does not show those items without a navigation bar. The view also hid the system back button with `.navigationBarBackButtonHidden(true)`. The form itself was on screen, and `onCancel` already returned to page 1, but the control that called it was in the missing toolbar. The user had no Back and no Save.

The buttons were not clipped or scrolled off screen. They were never installed in the visible hierarchy.

## Files modified

- `Apple/Neo/Neo/Features/Onboarding/OnboardingView.swift`
- `Apple/Neo/Neo/Features/Pets/EditPetProfileView.swift`
- `Apple/Neo/Neo/Features/Pets/EditPetProfileViewModel.swift`
- `Apple/Neo/NeoTests/AuthOnboardingRoutingTests.swift`

## Navigation

`OnboardingView` still uses the same page value. Pages 0 and 1 are unchanged. The pet form stays mounted while the user is on an earlier page, with hit testing and accessibility turned off. Back calls the existing `onCancel`, which sets the page to 1. It does not sign out, does not restart onboarding, and does not insert a pet. The draft stays in the same view model.

Additional pet creation still uses the same form. Its upper-left control is Cancel. Cancel still asks before discarding unsaved changes, then dismisses the sheet or navigation push. It does not add a second `NavigationStack`.

Editing an existing pet still uses the navigation-bar Cancel and Save actions. Those screens are already inside a navigation stack. The creation button is not added there, so Save is not duplicated.

The first two onboarding screens have no “Step N of 3” indicator, so the pet screen does not add “Step 3 of 3”.

## Primary button

New pets, including the first pet and any later pet, get a bottom `safeAreaInset` labeled **Create Pet Profile**. The form scrolls behind it. The inset sits in the bottom safe area, above the home indicator, and moves with the keyboard safe area. The toolbar Save item is hidden for new pets so there is only one save control.

The button stays visible when the form is incomplete. It is disabled, at reduced opacity, until name and species are valid and any optional weight, personality, or approximate age that was entered is valid. The missing or invalid messages stay above the button and on the matching fields. Breed, sex, reproductive status, birthday, weight, photo, and the other optional fields are not required.

While saving, the button shows a progress indicator and the label Saving, and it ignores another tap. `save()` still returns immediately when a save is already in progress or has already succeeded.

## Validation and save routing

Validation is still `PetValidation.errors`. `canSubmitProfile` is that result plus the existing approximate-age limit. `save()` writes those errors, then uses the existing photo upload and `pets.upsert` on the pet id. A retry uses the same id, so it does not create a second row.

On success, `PetLibrary.noteSaved(_:created:)` selects the pet, stores the active pet id, marks onboarding complete for the first pet, and sets the in-memory toast “[Pet Name] is ready!”. The route becomes Home because the account now has a pet. The toast is the existing overlay and clears itself after 3 seconds. There is no Continue step.

On failure, the screen stays up, the draft remains, `serverError` is shown, the button is enabled again, onboarding stays incomplete, and the toast is not set.

## Regression coverage in source

- First-pet save still selects that pet, stores one row, completes onboarding, routes Home, and sets the 3-second toast. Covered by `testFirstPetWelcomeThenHomeUsesTheSavedName`.
- A second pet still selects the new pet and shows its own toast. Editing that pet does not show the creation toast. Covered by `testAdditionalPetSelectsTheNewProfile`.
- A rejected insert keeps the draft, shows the error, and does not complete onboarding or show the toast. Covered by `testFailedInsertKeepsTheDraftAndDoesNotAnnounceSuccess`.
- Name and species are required. Empty breed, weight, and favorite toy are not. An invalid weight blocks save and leaves the user in onboarding. Covered by `testCreatePetProfileWaitsForNameAndSpeciesOnly`.

These tests were not run.

## Build and runtime

**NOT VERIFIED.** No `xcodebuild` run, no simulator, and no device pass. Smaller and larger iPhone layouts, keyboard overlap, VoiceOver, and Dynamic Type were not exercised.

## Remaining manual testing

After Xcode is available:

```bash
xcodebuild -project Apple/Neo/Neo.xcodeproj -scheme Neo -destination 'platform=iOS Simulator,name=iPhone 16' test
```

Then, on a small and a large iPhone:

1. Register a new account and confirm it stays signed in.
2. Continue through the first two onboarding screens.
3. Confirm Back and Create Pet Profile are visible on the pet form.
4. Scroll the form and open the keyboard. Confirm the button stays reachable.
5. Leave name or species empty and confirm the button stays disabled and names the missing field.
6. Go Back and forward again and confirm the typed profile is still there.
7. Create the pet and confirm exactly one row, Home shows that pet, and “[Pet Name] is ready!” disappears after 3 seconds.
8. Add another pet from an existing account and confirm Cancel leaves the screen and Create Pet Profile selects the new pet.
9. Edit an existing pet and confirm the navigation Save still updates it without a second button or a creation toast.
10. Sign in as an account that already has a pet and confirm onboarding is skipped.
11. Force a failed save and confirm the draft remains, the error is shown, and Home does not open.
