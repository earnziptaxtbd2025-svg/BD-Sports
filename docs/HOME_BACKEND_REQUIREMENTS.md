# STEP 1.5 — Backend requirements for the Home Page

The client cannot be the security boundary. These must be enforced **server-side**
(Firestore/Supabase RLS rules, API authorization, etc. — whatever your backend is).

## Must be enforced on the backend

1. **Visibility** — public queries return only published + approved tournaments
   with status `upcoming` or `ongoing`. Never `draft`, `pending approval`,
   `cancelled`, `completed` (for these Home sections).
2. **No private data** — public responses must not contain organizer phone/email,
   internal notes, payment info, or any private user data. `organizerName` is the
   public display name only.
3. **Featured** — a trusted field (e.g. `is_featured`) that only admins/staff can
   set. The client never decides what is featured.
4. **Bounded queries** — honour `limit`; never return the full collection.
5. **Auth** — guests may read public data; user-specific data (`loadViewer`)
   requires a valid session and returns only the caller's own profile.

## Data the repository adapter needs to provide

| Method | Needed backend capability | Index / notes |
|---|---|---|
| `featuredTournaments` | filter `is_featured = true` + visible status | |
| `nearbyTournaments` | filter by union / upazila / district id, or nationwide | needs area ids on tournaments (Step 1.2 hierarchy) |
| `newTournaments` | order by `created_at` desc | index on `created_at` |
| `upcomingTournaments` | `status = upcoming`, `start_date >= fromUtc`, order asc | index on `start_date` |
| `popularTournaments` | rank by a **real** signal (registered teams / participants / verified views) | If none exists return `supportsPopularity = false`; the section hides itself |
| `matches` | `start_at >= startUtc AND start_at < endUtc`, order asc, with team names, logos, tournament name, venue, status | index on match `start_at`; join/denormalise tournament name + team logos to avoid N+1 |
| `loadViewer` | current user's display name, avatar URL, and saved union/upazila/district (id + name); guest → `HomeViewer.guest` | |

Timestamps should be returned as UTC instants. The client converts to Bangladesh
time (UTC+6) for display and for "today / tomorrow".

## Error mapping (adapter responsibility)

Map transport errors to `HomeDataException(kind)`:
no connectivity → `offline`; request timeout → `timeout`; 5xx / backend
failure → `server`; anything else → `unknown`. Never put raw messages, URLs,
tokens or stack traces in the exception.

## Not provided yet (needs backend work if you want it)

* A popularity signal, if you don't already store registered-team counts or views.
* A searchable area list (to let users pick an area other than their profile's).
* Server-side caching / CDN-resized poster images (smaller posters = faster on budget phones).
