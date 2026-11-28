# Location and map (Step 1.2)

## What it does

- **Area** (`LocationPickerSheet`, opened by `LocationPickerField`): used now in the
  profile. Used later in Create Tournament (Step 1.3), the Home area selector (1.5) and
  search filters (1.6).
- **Ground** (`GroundLocationField`): ground name, a Google Maps link, and a pin on a map
  inside the app. Used by Create Tournament (Step 1.3) and Grounds (Step 3.12).

## How the area works

- **Division** (8) and **district** (64) are chosen from built-in lists. Choosing a
  district fills in its division. A district of another division does not stay.
- Then the person chooses **Village** or **City or town**, and types the rest. Nothing
  else comes from a list, so any village, town or road can be written.

| | Typed parts |
|---|---|
| Village | upazila, union, village |
| City or town | city (city corporation, pourashava or town), thana, ward no., area, road, house no. |
| Both | extra details ("near the central mosque") |

- Only the parts of the chosen kind are kept.
- Every part is optional. Only the division is needed to confirm.
- The summary line goes from the smallest place to the biggest, for example
  `House 12/A, Road 5, Banani, Ward 19, Gulshan, Dhaka North City Corporation, Dhaka`.
  A number such as `12`, `12/A` or `5-B` gets its label ("Road 5"). Other text is shown
  as typed. Repeats such as "Dhaka, Dhaka" are left out.
- Searches ("tournaments in my district") use the division and the district, which are
  exact. The typed parts are for people to read.

## Ground and map

- A Google Maps link must be an https link to Google Maps. Anything else (other
  websites, `javascript:`) is refused, because links are opened for other people.
- A pin must be inside Bangladesh. A link with the point inside it places the pin by
  itself. A short link (maps.app.goo.gl) hides the point: it can still be opened.

## Google map inside the app

The map needs a Google Maps key. Without it the app still works: the ground screen shows
the Maps link, the pin position and an "Open in Maps" button.

1. Go to console.cloud.google.com and create a project.
2. Turn on billing (Google asks for a card). Maps may stay free for small use, but check
   the current prices yourself.
3. **APIs and services > Library**: turn on **Maps SDK for Android**.
4. **Credentials > Create credentials > API key**.
5. Edit the key: under *API restrictions* choose **Maps SDK for Android** only.
   (Restricting by app is not possible yet: the test APK is signed with a different key
   on every build. Do it when the app has a fixed release signing key, Step 1.16.)
6. In Google Cloud set a **budget alert** and a daily **quota** limit, so a leaked key
   cannot cause a big bill.
7. In GitHub: **Settings > Secrets and variables > Actions > New secret**. Name:
   `GOOGLE_MAPS_API_KEY`, value: the key.
8. Build a new APK. The build adds the key and switches the map on by itself.

The key is inside the APK and can be found by someone who looks. That is normal for
mobile map keys, which is why steps 5 and 6 matter.

## Code map

| File | Job |
|---|---|
| `core/location/district.dart` | 64 districts |
| `core/location/area_location.dart` | The area: lists plus typed parts, summary, saving |
| `core/location/map_pin.dart`, `maps_link.dart`, `ground_location.dart` | Ground, pin, link checks |
| `core/location/map_view_factory.dart`, `google_map_view.dart`, `map_providers.dart` | The map (Google) behind a small interface, so tests need no real map |
| `core/widgets/location_picker_sheet.dart`, `location_picker_field.dart` | Area screen and field |
| `core/widgets/ground_location_field.dart`, `map_picker_sheet.dart` | Ground fields and the pin map |
| `supabase/migrations/0002_profile_area.sql` | Database columns for the profile area |

Tests: `test/location_test.dart`, `test/location_widgets_test.dart`.
