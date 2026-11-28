# Home page (Step 1.5)

The Home tab shows, top to bottom: search bar, banner, three quick actions (Step 0.5), then
the Step 1.5 sections, then Live matches (placeholder until Step 2.4) and quick links.

## Step 1.5 sections (roadmap)

* Football / Cricket / All selector.
* Location selector: My area (nearby), My union, My upazila, My district, All Bangladesh.
  No GPS here (GPS is Step 3.1): "nearby" is the most specific area saved on the profile.
* Featured tournament, Today's matches, Tomorrow's matches, Near you / area tournaments,
  New, Upcoming, Popular.
* Pull down to refresh. Every section loads and fails on its own, with a retry button.

## How it is built

```
lib/features/home/domain/        Tournament, MatchSummary, location types, HomeRepository
lib/features/home/application/   HomeController, rules, Bangladesh time, providers
lib/features/home/data/          local_home_repository.dart (the adapter, see below)
lib/features/home/presentation/  home_page.dart (the tab), home_sections_view.dart, widgets
```

The Step 1.5 module was written without the project, so it has its own small models and
talks to the data through `HomeRepository`. `LocalHomeRepository` connects it to the
tournaments saved on the phone:

| Home page | In this project |
|---|---|
| Upcoming | Published, Registration open, Registration closed |
| Ongoing | Ongoing |
| Hidden | Draft, Pending approval, Completed, Cancelled |
| Area by district | exact district code |
| Area by upazila / union | typed text (Step 1.2), compared in one shape (trimmed, lower case) |

## Not showing yet (the section is hidden or empty, nothing is invented)

| What | Needs |
|---|---|
| Featured | an admin-only "featured" flag (Step 1.14) |
| Popular | registered-team counts (Step 1.7) |
| Today / Tomorrow matches | matches (Step 1.9) |
| Poster pictures | pictures are only on the phone, there is no picture address until the server is connected |
| Tournaments of other people | the server (Step 1.14 and the backend stage); now only tournaments saved on this phone show |

Server rules for the later backend are in `docs/HOME_BACKEND_REQUIREMENTS.md`.

## Look

The sections keep the Step 1.5 module's own dark colours (`home_tokens.dart`), shown inside
a dark panel so they are readable in light and dark mode. Mapping them to the app design
system (`AppPalette`) is a later clean-up.
