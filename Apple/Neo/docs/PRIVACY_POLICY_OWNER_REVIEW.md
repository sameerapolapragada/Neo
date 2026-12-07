# Privacy policy owner review

Internal checklist. Do not link this file from the public website. It is not attorney-reviewed legal advice.

The public pages are in `website/`. They describe the native iOS app in `Apple/Neo` as of 7 December 2026. They do not describe the older Expo app at the repository root.

## Facts that must be confirmed before the URL is submitted to App Store Connect

1. Legal operator name. Build credentials show an individual Apple team, `J6GC865G4N`, named SRI KRISHNA SAI SAMEERA POLAPRAGADA. That name was not copied onto the public page because this file has not been confirmed as the privacy-policy controller.
2. A monitored privacy and support email address. None exists in the app, the website, or the repository. The public pages say so. Apple’s privacy-policy field usually expects a way to contact the developer.
3. Public HTTPS domain. No custom domain, GitHub Pages site, or other web host is configured. `https://YOUR-DOMAIN/privacy` cannot be filled in until the operator chooses a host.
4. Supabase project region and whether provider backups, logs, or deleted Auth users are retained after `delete-account` returns `deleted`. Backups were not inspected. The local function source says `NOT DEPLOYED` at the top, while a 26 November 2026 audit found a hosted `delete-account` function active at version 3. The deployed source was not compared with git. Do not claim instant or complete erasure of backups.
5. Hosted Auth settings: email confirmation, redirect allow-list, SMTP, and whether any non-email provider is enabled. The local `config.toml` is not the hosted configuration. The app only offers email and password.
6. App Store Connect privacy nutrition labels. They were not readable from this session. Compare them with the categories below before submission. Do not mark an AI symptom checker as available.
7. Whether the operator will appoint an EU representative or any US state privacy agent. The public page says those appointments are not confirmed.
8. Whether a future AI symptom checker will be added. It is not in the shipping app and is excluded from the policy on purpose.

## App Store Connect comparison

Suggested labels from the iOS source, not from the App Store Connect form:

| Likely label | In the app | Not in the app |
| --- | --- | --- |
| Contact info: email | Yes, Supabase Auth | Phone number |
| Identifiers: user id | Yes, Auth user UUID | Device advertising id |
| User content: photos | Yes, photo library JPEGs in private storage | Camera permission is not declared |
| User content: other | Pet profiles, moments, Paw Check notes, weights | Public posts or contacts |
| Product interaction / analytics | No analytics SDK | Do not claim “data not collected” for provider logs |
| Crash data | No crash SDK in the app | Apple’s own diagnostics, if the user shares them |
| Purchases | None | |
| Health (human) | Paw Check is pet, owner-reported wellness, not a human health record | Do not describe it as human Health data unless App Review requires that category |
| Tracking | No tracking SDK and no cross-app tracking code | Do not answer the tracking questionnaire from this file alone |

## Account deletion gap

Deletion is implemented when a pet profile is open: Profile tab, gear or Preferences, password, Delete Account, Delete Forever. The server call is `SupabaseAccountDeletion`, and the app signs out only when the response status is `deleted`.

The empty profile screen and the failed-profile screen do not link to Account. A person with no loaded pet cannot reach deletion in the app. Deleting the app does not delete the server account. Report this separately from the policy. Do not describe deletion as available on every screen.

Local leftovers after a confirmed deletion, from source: Little Moment UserDefaults are not all removed; an already issued session or signed photo URL can work until it expires. Sign-out cancels local notifications but does not wipe every reminder preference.

## What the public pages deliberately omit

- Supabase project URL, anon key, service-role handling, and table names.
- User counts and any pet records from the November audit.
- Encryption certification, “zero tracking,” data portability, and a fixed backup retention period.
- The root Expo app’s Comic Sans prototype, which is not the TestFlight product.
