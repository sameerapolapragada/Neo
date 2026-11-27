# Neo Supabase database, authentication, and storage audit

Audit date: 26 November 2026.  
Project: Neo, ref `hsfbuaefataujdzglexm`, API host `hsfbuaefataujdzglexm.supabase.co`.  
Scope: native SwiftUI app in `Apple/Neo`, migrations in `Apple/Neo/Supabase`, and the linked hosted database.  
Method: source inspection plus read-only metadata and aggregate queries through the Supabase CLI (`db query --linked`). No rows of user content were selected. No schema, policy, auth, storage, or application change was made.

Labels:

- **VERIFIED LIVE** — read from the hosted database on this date.
- **VERIFIED SOURCE** — read from Swift, SQL, or the Edge Function source in this repository.
- **INFERRED** — a reasonable conclusion that was not independently proven.
- **NOT VERIFIED** — not checked, or not safe to check.

`Apple/Neo/docs/database-architecture.md` is stale. It omits Paw Checks, weight entries, and moment tags, and it says the local Supabase directory is not linked. The CLI workdir `Apple/Neo` is linked to this hosted project. `Apple/Neo/Supabase/schema.sql` is a superseded draft and must not be executed. `Apple/Neo/Supabase/config.toml` describes a local stack (`site_url` is loopback, email confirmation is off). It is not the hosted Auth configuration.

## 1. Executive findings

Neo stores accounts in Supabase Auth, not in a public profile table. The email address lives in `auth.users.email` and is copied onto `auth.identities.email` for the email provider. There is no `public.profiles` or `public.users` table. Application rows point at `auth.users.id` through `owner_id`.

The hosted `public` schema contains only nine Neo tables. All nine have row level security enabled. There is no Timeline table, no care-reminder table, no family-sharing table, and no `companion_memories` table. The iOS client still contains a repository aimed at `companion_memories`, but that table is absent and the current screens do not call it.

On 26 November 2026 the hosted project held 1 confirmed email account, 2 pets owned by that account, 2 moments, 2 moment photos, 2 Paw Checks, 2 weight entries, and 2 private storage objects. Integrity counts for missing owners, pets, and moments were all 0. Those counts are aggregates, not a sample of the records.

The iOS client is built to use the anon or publishable key and to refuse a service-role key. Direct client `DELETE` is revoked for pets, moments, and moment media. Pet, moment, and account removal are intended to go through Edge Functions that use the service role only on the server. Paw Checks and weight entries can still be deleted by the owning authenticated user.

## 2. Technologies in use

| Technology | Status | Evidence |
|---|---|---|
| Supabase Auth, email and password | Used | **VERIFIED SOURCE** sign-up, sign-in, reset, and callback. **VERIFIED LIVE** one `email` identity |
| Supabase PostgreSQL | Used | **VERIFIED LIVE** nine `companion_*` tables |
| Supabase Storage | Used | **VERIFIED LIVE** private bucket `companion-pet-media` |
| Supabase Edge Functions | Used | **VERIFIED LIVE** `delete-account`, `delete-pet`, `delete-moment`, `cleanup-storage` are ACTIVE |
| Supabase Realtime | Not used by Neo tables | **VERIFIED LIVE** no `public` table is in `supabase_realtime`. **VERIFIED SOURCE** no Realtime subscription in Swift |
| SwiftData | Not used | **VERIFIED SOURCE** |
| Core Data | Not used | **VERIFIED SOURCE** |
| UserDefaults | Used for device-local state | **VERIFIED SOURCE** |
| Keychain API in Neo source | Not called by Neo | **VERIFIED SOURCE**. Session storage is the Supabase SDK default, which is **INFERRED** to be the Keychain because the app does not pass a custom session store |
| Local JSON files | Not used as a database | **VERIFIED SOURCE**. Little Moment state is JSON inside UserDefaults |
| In-memory state | Used for the open session | **VERIFIED SOURCE** `PetLibrary`, `MomentBoard`, signed-URL cache |

No Apple Sign In, Google Sign In, or anonymous sign-in screen exists. **VERIFIED SOURCE.** The local `config.toml` also leaves Apple and other external providers disabled, but that file is not the hosted Auth config. **NOT VERIFIED:** whether the hosted dashboard has any external provider enabled. **VERIFIED LIVE:** the only identity provider currently present is `email`, and `auth.users` has 0 anonymous users.

A person cannot use the pet, moment, Paw Check, or weight features while signed out. The signed-out gate shows sign-in. **VERIFIED SOURCE.**

## 3. Authentication and accounts

### How an account works

1. Registration is `client.auth.signUp` with email, password, and redirect `com.neo.petcompanion://auth/callback`. If Auth returns a user without a session, the app asks the person to confirm email. **VERIFIED SOURCE.**
2. Sign-in is `client.auth.signIn` with email and password. **VERIFIED SOURCE.**
3. Password reset emails use the same callback. A pending-recovery flag is stored in UserDefaults under `neo.pendingPasswordRecovery`. **VERIFIED SOURCE.**
4. Restart calls `client.auth.session` and, when a session exists, rebuilds `PetLibrary` for that user id. **VERIFIED SOURCE.**
5. Sign-out calls Auth `signOut`, then local `signOut` if the server call fails, cancels Little Moment notifications, clears the in-memory library and signed-URL cache, and removes that account's selected-pet id. **VERIFIED SOURCE.**
6. Account deletion re-checks the password, then `POST`s the user JWT to `functions/v1/delete-account` with `confirm: true`. The function source deletes storage, then companion rows, then the Auth user. **VERIFIED SOURCE.** The hosted function `delete-account` is ACTIVE, version 3, updated 20 November 2026. **VERIFIED LIVE.** The deployed function body was not downloaded, so exact equality with the local file is **NOT VERIFIED.**

The app identifies a person by `auth.users.id` (a UUID). It does not keep a public copy of the email. The email is read back from the Auth session only when account deletion needs to re-check the password. **VERIFIED SOURCE.**

### Where the email is stored

| Location | Email column | Role |
|---|---|---|
| `auth.users.email` | Yes | Supabase-managed account record. Also holds `encrypted_password`, confirmation timestamps, `raw_app_meta_data`, `raw_user_meta_data`, `is_anonymous`, `created_at`, `deleted_at` |
| `auth.identities.email` | Yes | Provider identity. Current provider is `email` |
| `public.*` | No email column | **VERIFIED LIVE** |

`auth.users` columns present on the host, names only: `id`, `aud`, `role`, `email`, `encrypted_password`, `email_confirmed_at`, `invited_at`, confirmation and recovery token columns, `last_sign_in_at`, `raw_app_meta_data`, `raw_user_meta_data`, `created_at`, `updated_at`, `phone`, `confirmed_at`, `banned_until`, `is_sso_user`, `deleted_at`, `is_anonymous`, and the related change-token columns. **VERIFIED LIVE.** No values from those columns were read except the aggregates below.

| Aggregate | Count |
|---|---|
| Auth users | 1 |
| Users with an email | 1 |
| Email confirmed | 1 |
| Unconfirmed | 0 |
| Anonymous | 0 |
| Phone set | 0 |
| Banned | 0 |
| `deleted_at` set | 0 |
| Identities with provider `email` | 1 |

Hosted confirmation policy, redirect allow-list, and SMTP settings were not read from the Auth API. **NOT VERIFIED.** The local config sets `enable_confirmations = false` and must not be treated as the hosted setting. The app is written to handle a confirmation-required sign-up. **VERIFIED SOURCE.**

### Does deleting the Auth user remove application data?

`owner_id` on every Neo table references `auth.users(id)` with `ON DELETE CASCADE`. **VERIFIED LIVE.** Deleting the Auth user therefore deletes companion rows through foreign keys.

Storage objects are not in those foreign keys. The `delete-account` function removes canonical objects before it deletes the Auth user. **VERIFIED SOURCE.** Deleting a user from the Auth dashboard, outside that function, can leave storage objects. **INFERRED** from the absence of a Neo trigger on `auth.users` and the function's explicit storage step. That dashboard path was not executed. **NOT VERIFIED** as a runtime experiment.

Orphan companion rows are not present today: 0 pets lack an Auth user, and 0 moments, media rows, tags, Paw Checks, or weights lack their parent. **VERIFIED LIVE.** Orphans remain possible if a service-role write bypasses the triggers or if a storage delete fails after the database delete. The deletion jobs and storage-cleanup tables exist to resume that case. Both are empty. **VERIFIED LIVE.**

## 4. Database inventory

### Schemas

| Schema | What it is | Neo-owned |
|---|---|---|
| `public` | Nine `companion_*` tables. No views, no enums | Yes |
| `auth` | Supabase Auth tables, including `users`, `identities`, `sessions`, `refresh_tokens`, MFA, SSO, and OAuth tables | No |
| `storage` | Supabase Storage tables, including `buckets` and `objects` | The bucket `companion-pet-media` and its policies are Neo's |

No other custom schema is used by Neo. **VERIFIED LIVE.**

Applied migration versions match the five files in `Apple/Neo/Supabase/migrations`: `20261105010000`, `20261105010100`, `20261105010200`, `20261106010000`, `20261120020000`. **VERIFIED LIVE.**

`companion_memories` is referenced by `SupabaseMemoryRepository` and is not in the database. **VERIFIED LIVE** and **VERIFIED SOURCE.** The current tabs do not construct the old scrapbook screens. **VERIFIED SOURCE.**

There is no unused Neo table in the live `public` schema. The operational tables `companion_account_deletions`, `companion_deletion_jobs`, and `companion_storage_cleanup` have 0 rows and are not read by the iOS client. They are used by the deletion functions. **VERIFIED SOURCE.**

### Row counts

| Table | Rows | RLS | Forced RLS |
|---|---|---|---|
| `companion_pets` | 2 | Enabled | No |
| `companion_moments` | 2 | Enabled | No |
| `companion_moment_media` | 2 | Enabled | No |
| `companion_moment_tags` | 0 | Enabled | No |
| `companion_paw_checks` | 2 | Enabled | No |
| `companion_weight_entries` | 2 | Enabled | No |
| `companion_account_deletions` | 0 | Enabled | No |
| `companion_deletion_jobs` | 0 | Enabled | No |
| `companion_storage_cleanup` | 0 | Enabled | No |

There are no generated columns and no soft-delete timestamp. `deletion_pending` is an in-progress lock, not a trash folder. **VERIFIED LIVE.**

### `public.companion_pets`

One pet profile. `owner_id` is the account boundary. A user may own many pets. A pet has one owner. There is no household or caregiver table.

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `id` | uuid | No | `gen_random_uuid()` | Primary key | Pet id |
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade; unique with `id` | Account owner |
| `name` | text | No | | Trimmed length at least 2 | Display name |
| `species` | text | No | | Dog, Cat, Rabbit, Bird, Guinea Pig, Other | Species |
| `breed` | text | No | `''` | | Free-text breed |
| `birthday` | date | Yes | | | Date of birth when known |
| `adoption_date` | date | Yes | | | Adoption date |
| `weight` | numeric | Yes | | Null or greater than 0 | Undated profile weight |
| `weight_unit` | text | No | `lbs` | `lbs` or `kg` | Unit for the profile weight |
| `favorite_toy` | text | Yes | | | Favorite toy |
| `personality` | text | No | `''` | Length at most 200 | Personality. Swift maps this as `bio` |
| `profile_photo_path` | text | Yes | | Owner, pet, and `profile/{uuid}.jpg` shape, or null | Storage object path, not the image bytes |
| `gender` | text | No | `Unknown` | Male, Female, Neutered, Spayed, Unknown | Legacy combined sex and reproductive label |
| `microchip_id` | text | Yes | | | Stored, not a primary screen field in the current profile form |
| `is_favorite` | boolean | No | false | | Favorite pet flag |
| `created_at` | timestamptz | No | `now()` | | Created |
| `updated_at` | timestamptz | No | `now()` | Trigger | Updated |
| `deletion_pending` | boolean | No | false | Client cannot set it | Deletion lock |
| `sex` | text | No | `unknown` | male, female, unknown | Owner-reported sex |
| `reproductive_status` | text | No | `unknown` | yes, no, unknown | Spayed or neutered. Not a clinical record |
| `age_status` | text | No | `unknown` | known, approximate, unknown | How age should be read |
| `approximate_age` | text | Yes | | 1 to 40 trimmed characters, or null | Text age when the birthday is unknown |
| `size_category` | text | No | `unknown` | small, medium, large, extra_large, unknown | Size |
| `breed_identity` | text | No | `unknown` | known, mixed, unknown | Whether the breed text is known, mixed, or unknown |

Indexes: primary key, unique `(id, owner_id)`, `companion_pets_owner_created_idx` on `(owner_id, created_at desc)`.

### `public.companion_moments`

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `id` | uuid | No | `gen_random_uuid()` | Primary key; unique with `owner_id` | Moment id |
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade | Account owner |
| `pet_id` | uuid | No | | FK `(pet_id, owner_id)` to `companion_pets` on delete cascade | Parent pet. The same owner is required |
| `title` | text | No | | Trimmed length 1 to 100 | Title |
| `caption` | text | No | `''` | Length at most 300 | Description |
| `category` | text | No | | Daily, Adventure, Milestone | Category |
| `moment_date` | date | No | | | Event date. Separate from `created_at` |
| `is_favorite` | boolean | No | false | | Favorite |
| `created_at` | timestamptz | No | `now()` | | Created |
| `updated_at` | timestamptz | No | `now()` | Trigger | Updated |
| `deletion_pending` | boolean | No | false | | Deletion lock |

Indexes: primary key, unique `(id, owner_id)`, unique-backed timeline index `(owner_id, pet_id, moment_date desc, created_at desc, id desc)`, category index.

### `public.companion_moment_media`

One row per photograph. Up to five are enforced by the replace function, not by a table check. Sort order is unique per moment.

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `id` | uuid | No | `gen_random_uuid()` | Primary key | Media row id |
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade | Account owner |
| `moment_id` | uuid | No | | FK `(moment_id, owner_id)` to moments on delete cascade | Parent moment |
| `storage_path` | text | No | | `{owner}/moments/{moment}/{uuid}.jpg` | Object path |
| `sort_order` | integer | No | 0 | At least 0; unique with `moment_id` | Display order |
| `mime_type` | text | No | `image/jpeg` | Must be `image/jpeg` | Type |
| `file_size` | integer | Yes | | 0 through 10485760, or null | Bytes |
| `width` | integer | Yes | | Null or greater than 0 | Pixels |
| `height` | integer | Yes | | Null or greater than 0 | Pixels |
| `created_at` | timestamptz | No | `now()` | | Created. No `updated_at` |

### `public.companion_moment_tags`

Relational tags, not a JSON array and not an enum.

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade; part of the primary key | Account owner |
| `moment_id` | uuid | No | | FK `(moment_id, owner_id)` to moments on delete cascade | Parent moment |
| `tag_key` | text | No | | One of 12 fixed keys | Tag |
| `created_at` | timestamptz | No | `now()` | | When the tag was saved |

Allowed keys: `playing`, `sleeping`, `eating`, `exploring`, `socializing`, `learning`, `cuddling`, `relaxing`, `outdoor`, `indoor`, `grooming`, `funny_moment`. The replace function keeps at most five. **VERIFIED SOURCE** and **VERIFIED LIVE** check constraint. The table is empty. **VERIFIED LIVE.**

### `public.companion_paw_checks`

One row per owner, pet, and local date.

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `id` | uuid | No | `gen_random_uuid()` | Primary key; unique with `owner_id` | Check-in id |
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade | Account owner |
| `pet_id` | uuid | No | | FK `(pet_id, owner_id)` to pets on delete cascade | Parent pet |
| `observation_date` | date | No | | Unique with owner and pet | The day being described |
| `appetite` | text | Yes | | Null or `normal`, `less`, `more`, `unsure` | Appetite. Null means unanswered |
| `energy` | text | Yes | | Null or `normal`, `lower`, `higher`, `unsure` | Energy |
| `mood` | text | Yes | | Null or `playful`, `relaxed`, `quiet`, `unsettled`, `unsure` | Mood |
| `observations` | text array | No | `'{}'` | Distinct values from the allowed set. `nothing_noticed` cannot be combined | Structured observations |
| `note` | text | Yes | | Null or 1 to 280 characters | Free-text note |
| `source` | text | No | `owner_reported` | Only `owner_reported` | Provenance |
| `created_at` | timestamptz | No | `now()` | | First save |
| `updated_at` | timestamptz | No | `now()` | Trigger | Last edit |

Allowed observation values: `drinking_more`, `drinking_less`, `vomiting`, `loose_stool`, `scratching`, `limping`, `other`, `nothing_noticed`.

### `public.companion_weight_entries`

Dated weights. Duplicate dates are allowed. The profile `weight` column is not copied here.

| Column | Data type | Nullable | Default | Constraints | Purpose |
|---|---|---|---|---|---|
| `id` | uuid | No | `gen_random_uuid()` | Primary key; unique with `owner_id` | Entry id |
| `owner_id` | uuid | No | | FK to `auth.users` on delete cascade | Account owner |
| `pet_id` | uuid | No | | FK `(pet_id, owner_id)` to pets on delete cascade | Parent pet |
| `measured_on` | date | No | | | Measurement date |
| `weight_value` | numeric | No | | Greater than 0 | Value in the entered unit |
| `weight_unit` | text | No | | `lbs` or `kg` | Unit entered |
| `source` | text | No | `owner_reported` | Only `owner_reported` | Provenance |
| `created_at` | timestamptz | No | `now()` | | Created |
| `updated_at` | timestamptz | No | `now()` | Trigger | Updated |

### Operational tables

`companion_account_deletions`: primary key `owner_id`, `stage` in `storage`, `records`, `auth`, `deleted`, `updated_at`. No client grants and no client policies.

`companion_deletion_jobs`: primary key `(owner_id, target_kind, target_id)`, `target_kind` in `moment` or `pet`, `status` in `pending`, `storage`, `records`, `complete`, optional `pet_id`, `object_paths text[]`. Service role only.

`companion_storage_cleanup`: primary key `(owner_id, object_path)`, `source` in `replaced`, `upload`, `deletion`. Service role only.

## 5. Ownership and relationships

```mermaid
erDiagram
  AUTH_USERS ||--o{ COMPANION_PETS : owns
  AUTH_USERS ||--o{ COMPANION_MOMENTS : owns
  AUTH_USERS ||--o{ COMPANION_MOMENT_MEDIA : owns
  AUTH_USERS ||--o{ COMPANION_MOMENT_TAGS : owns
  AUTH_USERS ||--o{ COMPANION_PAW_CHECKS : owns
  AUTH_USERS ||--o{ COMPANION_WEIGHT_ENTRIES : owns
  AUTH_USERS ||--o| COMPANION_ACCOUNT_DELETIONS : "deletion progress"
  AUTH_USERS ||--o{ COMPANION_DELETION_JOBS : "deletion jobs"
  AUTH_USERS ||--o{ COMPANION_STORAGE_CLEANUP : "object queue"
  COMPANION_PETS ||--o{ COMPANION_MOMENTS : has
  COMPANION_PETS ||--o{ COMPANION_PAW_CHECKS : has
  COMPANION_PETS ||--o{ COMPANION_WEIGHT_ENTRIES : has
  COMPANION_MOMENTS ||--o{ COMPANION_MOMENT_MEDIA : has
  COMPANION_MOMENTS ||--o{ COMPANION_MOMENT_TAGS : has
  COMPANION_PETS ||--o| STORAGE_OBJECTS : "profile path"
  COMPANION_MOMENT_MEDIA ||--|| STORAGE_OBJECTS : "storage path"
```

`AUTH_USERS` is `auth.users`. `STORAGE_OBJECTS` is `storage.objects` in bucket `companion-pet-media`. The profile link is a path column, not a foreign key. Moment media stores the path and the live rows currently match an object.

| Question | Result |
|---|---|
| Can one account own multiple pets? | Yes. The schema allows it. Live: 1 owner, 2 pets |
| Can a pet have multiple authorized users? | No. One `owner_id`. No share table |
| Does every pet have an Auth owner? | Yes today. 0 missing. Enforced by the foreign key |
| Does every moment, Paw Check, and weight belong to a same-owner pet? | Yes today. 0 missing. Enforced by composite foreign keys |
| Is ownership only application logic? | No. Foreign keys, triggers, and RLS all check the owner |
| Do parent deletes cascade? | Yes, database rows cascade from Auth user to pet to children. Storage does not cascade with the row |
| Are orphan rows possible? | Not through normal foreign keys. Storage orphans are possible if cleanup fails |

Triggers also reject `owner_id` changes on pets, moments, and media, and reject pet changes on Paw Checks and weights. **VERIFIED LIVE.**

## 6. Pet profile field map

Age shown on screen is derived from `birthday` or `approximate_age`. It is not its own column. Mixed breed is `breed_identity = mixed` plus the free-text `breed`, not a separate breed-component table. Unknown values are stored as explicit `unknown` or null, not guessed.

| Field | Swift model | Local storage | Supabase table | Column | Read/write |
|---|---|---|---|---|---|
| Pet id | `Pet.id` | Selected id only, in UserDefaults | `companion_pets` | `id` | Remote source of truth |
| Owner id | `Pet.ownerId` | Not stored as a profile | `companion_pets` | `owner_id` | Set from the Auth user. Trigger blocks changes |
| Name | `Pet.name` | No | `companion_pets` | `name` | Read/write |
| Species | `Pet.species` | No | `companion_pets` | `species` | Read/write |
| Breed | `Pet.breed` | No | `companion_pets` | `breed` | Read/write |
| Breed identification | `Pet.breedIdentity` | No | `companion_pets` | `breed_identity` | Read/write |
| Mixed breed | `BreedIdentity.mixed` | No | `companion_pets` | `breed_identity` | Same column. No breed-parts table |
| Sex | `Pet.sex` | No | `companion_pets` | `sex` | Read/write |
| Legacy gender | `Pet.gender` | No | `companion_pets` | `gender` | Still written. Overlaps sex and reproductive status |
| Birthday | `Pet.birthday` | No | `companion_pets` | `birthday` | Read/write. Null when unknown |
| Displayed age | `PetProfileDetails.ageLine` | Derived | None | None | Derived from birthday or approximate age |
| Approximate age | `Pet.approximateAge` | No | `companion_pets` | `approximate_age` | Read/write when age status is approximate |
| Age status | `Pet.ageStatus` | No | `companion_pets` | `age_status` | Read/write |
| Adoption date | `Pet.adoptionDate` | No | `companion_pets` | `adoption_date` | Read/write |
| Size | `Pet.sizeCategory` | No | `companion_pets` | `size_category` | Read/write |
| Profile weight | `Pet.weightValue` | No | `companion_pets` | `weight` | Read/write. Undated |
| Weight unit | `Pet.weightUnit` | No | `companion_pets` | `weight_unit` | Read/write for the profile field |
| Spayed or neutered | `Pet.reproductiveStatus` | No | `companion_pets` | `reproductive_status` | Read/write. Values `yes`, `no`, `unknown` |
| Personality | `Pet.bio` | No | `companion_pets` | `personality` | Read/write |
| Favorite toy | `Pet.favoriteToy` | No | `companion_pets` | `favorite_toy` | Read/write |
| Favorite flag | `Pet.isFavorite` | No | `companion_pets` | `is_favorite` | Read/write |
| Profile photograph | `Pet.photoPath` plus signed URL | Signed URL is memory only | `companion_pets.profile_photo_path` and Storage | path column | Read/write. 0 pets currently have a path |
| Microchip | `Pet.microchipId` | No | `companion_pets` | `microchip_id` | Column exists. The current edit form does not present it. **VERIFIED SOURCE** |
| Deletion lock | Not on the Swift `Pet` | No | `companion_pets` | `deletion_pending` | Server-controlled. Client row type omits it |

Selected pet id is local: UserDefaults key `neo.activePet.{owner uuid}`. It is cleared on sign-out and account deletion. It is not a copy of the pet. **VERIFIED SOURCE.**

## 7. Moments

Moments are remote. They are not stored as a local database. The open screen keeps them in `MomentBoard` until the next load. A reinstall or a second device sees the same rows because Supabase is the source of truth. **VERIFIED SOURCE.**

| Item | Storage |
|---|---|
| Moment id, pet id, owner id | `companion_moments` |
| Title, caption, category, favorite, event date | `companion_moments` |
| Created and updated timestamps | `companion_moments.created_at`, `updated_at` |
| Tags | `companion_moment_tags`, replaced by `companion_replace_moment_tags` |
| Photographs | Bytes in Storage. Metadata in `companion_moment_media` |
| Latest moment | Client chooses the greatest `createdAt`, then id. Not a database view |

Create and update use `SupabaseMomentRepository` upsert on `companion_moments`. Photos upload to `companion-pet-media`, then `companion_replace_moment_media` rewrites the media rows. Tags use `companion_replace_moment_tags`. Favorite is an update of `is_favorite`. **VERIFIED SOURCE.**

Delete is `functions/v1/delete-moment`, not a client `DELETE`. The function is ACTIVE, version 2. **VERIFIED LIVE.** The local function removes the moment's objects, then the service role deletes the row. Media rows cascade. Tag rows cascade. Replaced paths are queued in `companion_storage_cleanup`. **VERIFIED SOURCE.** Both live moment-media rows have a matching object, and both objects are under `moments/`. **VERIFIED LIVE.**

Direct client `DELETE` on moments and media is revoked, and triggers reject it unless the caller is the service role or a narrow replace/empty-moment setting is on. **VERIFIED LIVE** for the grants and triggers. A runtime delete attempt was not made. **NOT VERIFIED** as an exploit test.

Editing preserves the moment id. `updated_at` moves. `created_at` stays. `moment_date` is the event date and can differ from `created_at`. **VERIFIED SOURCE** and **VERIFIED LIVE** column split.

## 8. Paw Check and wellness

Paw Checks are remote rows in `companion_paw_checks`. The client loads and upserts them through `SupabaseWellnessRepository`. **VERIFIED SOURCE.**

Observations are a structured `text[]`, not JSON and not one free-text blob. The note is separate free text. Appetite, energy, and mood are nullable text with checks. Null means the question was not answered. `unsure` means the owner explicitly chose Not sure. `normal` means "as usual" in the current UI, but the stored word remains `normal`. **VERIFIED SOURCE** and **VERIFIED LIVE.**

One check-in per owner, pet, and `observation_date` is enforced by a unique constraint. Saving the same day updates that row. `created_at` remains the first save. `updated_at` changes. `source` is forced to `owner_reported`. There is no clinician source. **VERIFIED LIVE.**

The client may delete a Paw Check: authenticated has `DELETE`, and a delete policy exists. The normal screen edits by upsert rather than delete. **VERIFIED SOURCE** and **VERIFIED LIVE.**

This shape can support a later history of appetite, energy, mood, and the eight observation codes. It cannot support scored wellness, diagnoses, symptom onset, severity, duration, or medication without new columns or tables. **INFERRED** from the current constraints.

## 9. Timeline

The Timeline is not a table, view, or database function. `TimelineAssembly` builds events in memory from the selected pet, that pet's moments, Paw Checks, and weight entries, plus the pet's birthday and adoption date when those dates exist and are not in the future. **VERIFIED SOURCE.**

It does not copy those records into another table. Moment, Paw Check, and weight rows remain the source records. Event dates are `moment_date`, `observation_date`, `measured_on`, or the profile date. Creation timestamps are not the event date. Filters are local. A change shows up after the screen reloads those repositories. There is no Realtime subscription, so another device does not push the change. **VERIFIED SOURCE** and **VERIFIED LIVE** for the empty Realtime publication.

Adding a new event type requires a source record and a new case in `TimelineAssembly`. The Timeline itself does not need a migration. Vaccinations, medications, and reminders have no source table, so they cannot appear.

## 10. Other features

| Feature | Classification | Where it lives |
|---|---|---|
| Dated weight log | Remotely persisted | `companion_weight_entries`. Client can insert, update, and delete the owner's rows |
| Undated profile weight | Remotely persisted, separate | `companion_pets.weight` |
| Weekly summary | Derived | Counts Paw Checks and weights in the current calendar week. Reminder count is hardcoded 0 |
| Little Moment prompts | Local, plus a catalog in the app | 30 prompts are compiled in. Rotation and dismissal are UserDefaults. Notifications are local |
| Care reminders | UI only | The control is disabled and labeled Soon |
| Health records | UI only | Coming soon. No table |
| Nutrition | UI only | Coming soon. No table |
| Pet family sharing | UI only | Coming soon. No membership table |
| Preferences | Split | Little Moment reminder settings are local. Account actions are Auth |
| Old scrapbook memories | Not implemented in the live database | Swift still names `companion_memories`. The table does not exist |
| Subscriptions | Not implemented | No billing table or StoreKit client in this audit's source search |

Weight history survives reinstall. The weekly reminder count does not represent stored reminders.

## 11. Storage

One bucket. **VERIFIED LIVE.**

| Property | Value |
|---|---|
| Name | `companion-pet-media` |
| Public | No |
| File size limit | 10485760 bytes (10 MiB) |
| MIME types | `image/jpeg` only |
| Objects | 2, both under the `moments` prefix |
| Invalid paths | 0 |
| Object folder without a current Auth user | 0 |
| Storage owner different from the first path segment | 0 |
| Moment media rows without an object | 0 |
| Profile paths without an object | 0, because no pet has a profile path |

Path shapes, **VERIFIED SOURCE** and enforced by checks:

- Profile: `{owner-uuid}/pets/{pet-uuid}/profile/{file-uuid}.jpg`
- Moment: `{owner-uuid}/moments/{moment-uuid}/{file-uuid}.jpg`

The moment path does not include the pet id. The pet id is on the moment row.

Policies on `storage.objects`, all for `authenticated` and only this bucket: SELECT, INSERT, UPDATE, and DELETE require `owner = auth.uid()`, the first folder equal to `auth.uid()`, and `companion_media_path_ok`. There is no anon or public policy. **VERIFIED LIVE.**

The app displays images with signed URLs that last 600 seconds and are cached in memory. It does not persist those URLs. **VERIFIED SOURCE.**

Deleting a moment or account is supposed to remove objects before rows. Replacing a photo queues the old path. If that cleanup fails, `companion_storage_cleanup` holds the path. That queue is empty. **VERIFIED LIVE.** A failed cleanup can still leave an object that no row names. **INFERRED.** No such object was counted beyond the matching checks above.

Image width, height, byte size, and MIME type can be stored on `companion_moment_media`. Profile images do not have a metadata row, only the path column.

## 12. Row level security and credentials

Every Neo table has RLS enabled and not forced. **VERIFIED LIVE.** Forced RLS would also bind the table owner. The service role bypasses RLS. **INFERRED** from Supabase's service-role behavior and from the function comments. It was not tested by calling the service role.

| Table | SELECT | INSERT | UPDATE | DELETE | Who |
|---|---|---|---|---|---|
| `companion_pets` | Owner | Owner | Owner, and the trigger blocks owner changes | Policy exists, privilege revoked, trigger blocks non-service deletes | `authenticated` |
| `companion_moments` | Owner and pet exists | Owner and pet exists | Same | Policy exists, privilege revoked, trigger blocks | `authenticated` |
| `companion_moment_media` | Owner, moment, and pet | Same | Same | Policy exists, privilege revoked, trigger blocks except controlled replace | `authenticated` |
| `companion_moment_tags` | Owner and parent moment | Owner, moment, and pet | Grant exists. No UPDATE policy was returned | Owner | `authenticated` |
| `companion_paw_checks` | Owner and pet | Owner, pet, and pet not pending deletion | Owner, and the new pet must match and not be pending | Owner and pet | `authenticated` |
| `companion_weight_entries` | Owner and pet | Owner, pet, and pet not pending deletion | Same shape as Paw Checks | Owner and pet | `authenticated` |
| Deletion and cleanup tables | No client policy | No client policy | No client policy | No client policy | Service role bypass only |

`anon` and `public` have no table grants on these tables. **VERIFIED LIVE.**

Security-definer functions that an authenticated user may execute: `companion_replace_moment_media`, `companion_replace_moment_tags`, and `companion_abandon_empty_moment`. They use `auth.uid()` and the owner checks in their bodies. **VERIFIED SOURCE** for the function text in migrations. Execute grants are **VERIFIED LIVE.** `companion_paw_observations_ok` is also executable by `anon`. It only validates an array and does not read tables. **VERIFIED LIVE.**

The iOS client is given `SUPABASE_URL` and `SUPABASE_ANON_KEY` through the build configuration. `SupabaseKeyGuard` refuses a key whose JWT role is `service_role` and refuses a key that starts with `sb_secret`. **VERIFIED SOURCE.** The value installed in TestFlight was not opened for this audit. **NOT VERIFIED** by inspecting the binary. Edge Functions read the service role from their own environment. **VERIFIED SOURCE.** No service-role key was found in Swift.

What the design is intended to prevent:

- Another user's pets, moments, media, tags, Paw Checks, and weights, because policies compare `owner_id` to `auth.uid()`.
- Anonymous reads, because `anon` has no grants and no policies.
- Ownership reassignment, because triggers reject it.
- Direct pet, moment, and media deletes, because the privilege is revoked and triggers reject them.
- Storage reads and writes outside the caller's folder and the path grammar.

Cross-account runtime tests were not performed. **NOT VERIFIED** as a penetration test. Policy and grant inspection is **VERIFIED LIVE.**

Paw Check UPDATE policies check `owner_id = auth.uid()` in `USING`, and the pet check is in `WITH CHECK`. A row can be selected for update by owner id alone. The composite foreign key and the `WITH CHECK` pet clause still have to pass. This is narrower than a missing owner check, and it was not attack-tested. **VERIFIED LIVE** for the policy text. **NOT VERIFIED** as an exploit.

## 13. Local storage and sync

| Data | Mechanism | Also in Supabase | Source of truth | Logout | Reinstall or new device |
|---|---|---|---|---|---|
| Auth session | Supabase SDK default store | Auth session on the server | Server session, restored locally | Sign-out clears the local SDK session. A failed global sign-out still clears the local session. An already issued token can work until expiry | Gone on reinstall. Restored only by signing in |
| Selected pet id | UserDefaults `neo.activePet.{owner}` | No | Device preference | Cleared for that account | Lost. The app then selects a remaining pet |
| Password-recovery flag | UserDefaults `neo.pendingPasswordRecovery` | No | Device | Cleared when recovery completes | Lost |
| Little Moment rotation and dismissal | UserDefaults JSON per owner and pet | No | Device | Not deleted by sign-out. The key includes the owner id, so another account does not read it | Lost. The prompt calendar starts again |
| Little Moment reminder schedule | UserDefaults per owner, plus iOS notifications | No | Device | Notifications are cancelled. The stored preference was not removed in `finishLocalSession` | Lost |
| Signed image URLs | In-memory actor | The object remains in Storage | Storage object | Cache cleared | Lost. New signed URLs are created |
| Pets, moments, checks, weights | In memory while the screen is open | Yes | Supabase | Memory released | Reloaded after sign-in |
| Open drafts | View memory | No, until Save | Lost if the screen closes unsaved | Lost | Lost |

There is no offline queue and no conflict resolver. A failed request shows an error and leaves the unsaved draft on that screen. Two devices can each write. The database unique key makes the same day's Paw Check one row. The last successful upsert wins. Moments do not merge. **VERIFIED SOURCE.**

Sign-out does not wipe another account's UserDefaults keys. On a shared phone, the previous account's Little Moment JSON remains until the app is deleted. It is keyed by owner id and does not include the email. **VERIFIED SOURCE.**

## 14. Data lifecycle

| Event | What happens |
|---|---|
| Account creation | Auth creates `auth.users` and an email identity. No public profile row is inserted |
| Pet creation | Authenticated insert into `companion_pets`. The form does not insert until Save |
| Moment creation | Insert moment, upload JPEGs, replace media rows, replace tags |
| Paw Check and weight | Upsert or insert. Same-day Paw Check updates the existing row |
| Moment or pet deletion | Edge Function. Storage first, then service-role row delete. Children cascade |
| Account deletion | Password check, storage prefix removal, explicit deletes of jobs, tags, checks, weights, media, moments, and pets, then Auth user delete. Stages are recorded in `companion_account_deletions` |
| Failed deletion | The function returns `incomplete` with a stage. Calling it again is designed to resume. **VERIFIED SOURCE.** Not executed here |
| Export | No export function or screen |
| Backup | Supabase platform backups were not inspected. **NOT VERIFIED** |
| Soft delete | Not a user feature. `deletion_pending` only blocks writes during deletion |
| Retention policy | None in the schema |

`delete-pet` and `delete-moment` are ACTIVE version 2, updated 10 November 2026. `cleanup-storage` is ACTIVE version 2 from the same time. `delete-account` is ACTIVE version 3, updated 20 November 2026. **VERIFIED LIVE.** Their deployed source was not diffed against git. **NOT VERIFIED.**

## 15. Future-readiness constraints

This is not a proposed schema. It records what the current database can and cannot carry.

| Future need | Already present | Missing | Migration note | Privacy |
|---|---|---|---|---|
| Several pets per account | `owner_id`, and one live account already has two pets | Sharing across people | Low for more pets of one owner | Owner-scoped |
| Dogs and cats | Species check includes both, plus four more values | No species-specific clinical model | Low | Owner-reported |
| A stable pet identity | `companion_pets.id` | No public identifier, microchip is optional and not on the current form, no transfer of ownership | Ownership is permanent by trigger | Do not publish `owner_id` |
| Longitudinal wellness | Paw Check history, unique per day, source column | No severity, duration, onset, body system, or follow-up | Existing rows can stay. New facts need new columns or a child table | `source` is only `owner_reported` |
| Weight history | Dated entries with unit and source | No clinic source, no body-condition score | Existing rows can stay | Owner-reported |
| Care reminders | None | Schedule, completion, and time zone | New table. Do not pretend the Profile card is data | Reminders can reveal routines |
| Nutrition | None | Food, amount, schedule | New table | Feeding data is personal |
| Symptom journal and adaptive intake | Eight observation codes and a note | Question graph, answers over time, severity | Can reference `companion_paw_checks` or replace that flat row | Not a medical record today |
| AI symptom checker | None | Inputs, model version, output, and a statement that it is not a diagnosis | Do not overload `source` without a new allowed value | No consent or retention model exists |
| Vet visit summaries and records | None | Document, clinic, date, attachment | New tables and a private storage prefix | Higher sensitivity than moments |
| Family and caregivers | None | Membership, role, and RLS that is not `owner_id = auth.uid()` | High. Almost every policy assumes one owner | Sharing must be explicit |
| Free and paid plans | None | Entitlement store | Independent of pet rows | Do not put receipts in pet tables without a reason |
| Provenance and evidence | `source` on checks and weights, owner id, timestamps | Who answered, which app version, and whether a value was edited from null to normal | `created_at` versus `updated_at` already separates first write from edit | Do not treat current rows as research data |
| Research or model training | None | Consent, purpose limitation, de-identification, and withdrawal | Current rows were not collected for that purpose | Do not reuse them for research or training without a separate legal basis |

Preserving today's pets, moments, Paw Checks, and weights is practical because the keys are UUIDs and the child keys include `owner_id`. A multi-user design cannot be added only by relaxing RLS. The composite foreign keys define a pet as belonging to exactly one Auth user.

## 16. What this audit did not do

- No inserts, updates, deletes, migration runs, policy edits, or Auth setting changes.
- No download of private images, no listing of object names, and no select of emails, tokens, or user metadata values.
- No cross-account request attempted with a user JWT.
- No comparison of the deployed Edge Function source to the files in git.
- No reading of hosted Auth redirect or email-confirmation settings.
- No claim that the TestFlight binary was opened to inspect its key.

The live counts above are true for 26 November 2026. They will change as the account is used.
