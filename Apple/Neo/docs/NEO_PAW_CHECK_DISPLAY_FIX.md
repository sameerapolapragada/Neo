# Paw Check display fix

Date: 26 November 2026.

Runtime behavior on a device or simulator is **NOT VERIFIED**. This machine has Command Line Tools only (`xcode-select -p` is `/Library/Developer/CommandLineTools`). `xcodebuild` is not available, so the new tests were not executed.

No Supabase schema, RLS, or migration change was made. `companion_paw_checks` already stores `appetite`, `energy`, and `mood` as separate nullable text columns, with one row per owner, pet, and observation date.

## Root cause

The Paw Check page did not render the saved record. After a save, `PawCheckView` left the questionnaire on screen and listed earlier check-ins through `historySummary`. That helper returned the first available title in this order: mood, then appetite, then energy, then the word “Saved”. A completed check-in always has a mood, so the page showed only the mood title.

The questionnaire, view model, and repository already kept the three answers separate. The Timeline already printed every answered field. The page was the path that collapsed them.

## Persistence

Persistence of a completed check-in was already correct and was not the cause of the mood-only line.

`PawCheckViewModel.save` builds one `PawCheck` with the current appetite, energy, mood, observations, and note. It keeps `editingId` and `createdAt` when the day already has a row, and it sets `updatedAt` to the save time. `SupabaseWellnessRepository` upserts `companion_paw_checks` on `owner_id,pet_id,observation_date`. `PawCheckRow` maps each answer to its own column and decodes it with `fromStored`. Null remains unanswered. `unsure` remains “Not sure”. `normal` remains the stored value whose title is “As usual”.

One payload gap was fixed. The synthesized `Codable` implementation omitted nil keys. On a later update, a cleared appetite, energy, mood, or note could be left out of the JSON, and PostgREST would leave the previous column value in place. `PawCheckRow.encode(to:)` now writes those keys as JSON null when the answer is unanswered. Columns that still have a value are written as that value. The table shape did not change.

## Decoding

Decoding was not the cause. `PawCheckRow.check()` already restored appetite, energy, and mood independently, including a null column as `nil`. Unknown raw values still decode as `nil` rather than as “As usual”.

## What was limited to the page

The reported symptom was limited to Paw Check page rendering. Timeline metadata already listed every answered field. The page now uses the same `PawCheck` value and the same answer titles.

`PawCheckSummary.primaryAnswers` always returns three rows:

| Row | Symbol | Value |
| --- | --- | --- |
| Appetite | `fork.knife` | Saved title, or “Not answered” |
| Energy | `bolt` | Saved title, or “Not answered” |
| Mood & behavior | `face.smiling` | Saved title, or “Not answered” |

“Not answered”, “Not sure”, and “As usual” stay distinct. The summary does not invent an answer for a null column.

`PawCheckSummary.timelineText` is the Timeline line. It still omits unanswered fields, then adds observation titles, the note, and “Owner reported”. The event detail remains “Wellness check-in completed.”

## Files modified

- `Apple/Neo/Neo/Core/Models/PawCheck.swift` — shared summary rows and Timeline text.
- `Apple/Neo/Neo/Core/Models/TimelineAssembly.swift` — Paw Check metadata now calls `PawCheckSummary.timelineText`.
- `Apple/Neo/Neo/Core/Services/SupabaseWellness.swift` — upsert payload writes explicit nulls for unanswered answers and an empty note.
- `Apple/Neo/Neo/Features/Pets/PetCareViews.swift` — saved summary card, edit mode, and full historical cards.
- `Apple/Neo/Neo/Core/Components/ScreenComponents.swift` — optional scaffold background. The default is still cream, so other screens stay as they were. Paw Check uses ivory `#F6F2EB`.
- `Apple/Neo/NeoTests/PawCheckAndPetSelectionTests.swift` — summary, single-field edit, null payload, and failed-save coverage.

## Before and after

Before, a saved Paw Check stayed in the questionnaire and the history line showed only the mood title. Timeline showed appetite, energy, and mood.

After a successful save, the Paw Check page shows one completed card for the selected day: observation date, a Completed status, Appetite, Energy, Mood & behavior, observations when present, the note when present, and Edit Today's Paw Check (or Edit Paw Check for another day). Editing reopens the questionnaire with the saved answers filled in. Changing one answer sends all three current values. Historical cards show the same three answers, observations, and note. Choosing one opens that day in the summary card. The selected day is not repeated in the earlier list.

A failed save sets the error and does not switch to the completed card. `showsSavedSummary` stays false when nothing was stored. Answers typed into the form remain.

Same-day saves still upsert the existing row. The in-memory store used by tests keeps the original id and `createdAt`. The Supabase upsert uses the same conflict key and sends the original `created_at` with a new `updated_at`.

## Paw Check and Timeline consistency

Both screens read `PawCheck`. The page uses `primaryAnswers`. Timeline uses `timelineText` from the same type, and `TimelineAssembly.pawMetadata` only forwards that string. A null answer is “Not answered” on the page and is omitted from the Timeline line, which matches the previous Timeline behavior.

## Multi-pet isolation

Unchanged and still in place. Loads and saves pass the selected pet id and that pet’s owner id. `adopt` clears the open check-in, bumps the load generation, and reloads the selected pet. A late response whose pet id or generation no longer matches is ignored. `testLatePawCheckResponseCannotReplaceTheCurrentPet` and `testCreationRecordsStayWithTheChosenPet` cover that split. They were not run in this session.

## Build and test results

**NOT VERIFIED.** `xcodebuild` could not start because the active developer directory is Command Line Tools.

Tests added or extended, and not executed:

- `testSavedSummaryKeepsEveryAnswerAndTimelineUsesTheSameLabels`
- `testPawCheckPayloadKeepsUnansweredAnswersAsNull`
- `testPawCheckKeepsAnswersWhenSavingFails` now also expects no completed summary

Static review of the save, decode, summary, and Timeline paths is the only check completed here.

## Remaining manual testing

Run on a signed-in simulator or device after installing Xcode:

```bash
xcodebuild -project Apple/Neo/Neo.xcodeproj -scheme Neo -destination 'platform=iOS Simulator,name=iPhone 16' test
```

Then confirm these flows by hand:

1. Answer Appetite, Energy, and Mood, then save.
2. Confirm the save succeeds.
3. Confirm `companion_paw_checks` has all three columns for that row.
4. Confirm the Paw Check page shows all three answers.
5. Confirm Timeline shows the same answers.
6. Edit only Appetite and confirm Energy and Mood stay the same.
7. Edit only Energy and confirm Appetite and Mood stay the same.
8. Save observations and a note, and confirm both appear on the card and in Timeline.
9. Leave one answer empty and set another to Not sure. Confirm “Not answered” and “Not sure” both appear, and neither becomes “As usual”.
10. Relaunch the app and confirm the saved answers are still there.
11. Switch between two pets and confirm each pet keeps its own check-in.
12. Open an earlier day and confirm that card shows all three answers.
13. Edit the same day again and confirm there is still one row for that pet and date.
14. Force a failed save and confirm the page shows the error instead of Completed.
