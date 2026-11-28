# Step 1.15 — Basic Safety (Flutter / Dart version)

TS/TSX এর সব কিছু Dart এ convert করা হয়েছে। Feature একটাও বাদ যায়নি।

## ⚠️ সৎ কথা (আগে পড়ো)
- আমার এখানে Flutter/Dart SDK ছিল না, তাই **কোড compile বা test run করতে পারিনি**।
  সব ফাইল হাতে খুব ভালোভাবে review করেছি আর bracket check করেছি, কিন্তু প্রথমবার GitHub Actions এ
  `flutter analyze` ও `flutter test` চালিয়ে নিও। কোনো error এলে error লাইনটা আমাকে দিও, ঠিক করে দেব।
- **SQL ফাইল SQL ই থাকবে।** ওটা Supabase server এ চলে, app এ না। Dart app সেই function গুলো RPC দিয়ে call করে।
  তাই `supabase/migrations/...sql` আগে Supabase এ run করতে হবে (আগের মতোই)।

## Setup
1. `lib/features/safety/` আর `test/features/safety/` তোমার project এ কপি করো।
2. `flutter pub add supabase_flutter intl uuid`
3. `main()` এ:
```dart
WidgetsFlutterBinding.ensureInitialized();
await Supabase.initialize(url: '...', anonKey: '...');
await initSafetyLocale(); // বাংলা তারিখের জন্য (না দিলেও crash করবে না)
```
4. SQL migration Supabase এ run করো।
5. Dart SDK >= 3.0 লাগবে।

## ব্যবহার
```dart
import 'package:your_app/features/safety/safety.dart';

ReportButton(targetType: ReportTargetType.tournament, targetId: id, targetLabel: name); // রিপোর্ট বাটন
ReviewSection(tournamentId: id, isLoggedIn: loggedIn);   // scrollable এর ভেতরে রাখো
Navigator.push(context, MaterialPageRoute(builder: (_) => const MyReportsPage()));
// Admin (শুধু admin দের দেখাও; আসল permission server এ check হয়):
const AdminReportsPage()   // onOpenProfile / onOpenTournament / renderActions দিতে পারো
const AdminReviewsPage()
```
Tests এ `../../../lib/...` relative import আছে, চাইলে `package:your_app/...` করে নিতে পারো।

## ফাইল map
| আগে (TS) | এখন (Dart) |
|---|---|
| types.ts | types.dart |
| api.ts | api.dart |
| StarRating.tsx | star_rating.dart |
| ReportDialog.tsx | report_dialog.dart |
| ReviewSection.tsx | review_section.dart |
| MyReportsPage.tsx | my_reports_page.dart |
| admin/AdminReportsPage.tsx | admin/admin_reports_page.dart |
| admin/AdminReviewsPage.tsx | admin/admin_reviews_page.dart |
| index.ts | safety.dart |
| __tests__/*.tsx | test/features/safety/*.dart |
| (নতুন) | common.dart (shared widget, তারিখ format) |

## যা আগের মতোই আছে (হুবহু)
সব বাংলা message, report ও review নিয়ম, idempotency key, duplicate/rate-limit error mapping,
pagination, filter, claim/release, Under Review → Approve/Reject → Resolve flow, version conflict,
internal notes, hide/restore review, "যাচাইকৃত অংশগ্রহণকারী" badge, রেটিং বিতরণ, edit/delete নিজের review।

## Web থেকে একটু আলাদা (Flutter এর কারণে)
- Report form এখন bottom sheet (`showReportDialog`), report detail একটা আলাদা page।
- Admin search আর Tournament ID box এ 0.4 সেকেন্ড debounce দেওয়া (প্রতি অক্ষরে request যায় না)।
- Note যোগ করলে আগে লেখা "কারণ" box আর মুছে যায় না (web এ যেত, ওটা ছোট bug ছিল)।
- Error এ retry বাটন কয়েক জায়গায় যোগ হয়েছে।

## আগের মতোই এখনো সংযুক্ত করা নেই (নিজের project অনুযায়ী করতে হবে)
- `safety_is_verified_participant()` এখনো `false` দেয়, তাই কোনো "Verified" badge দেখাবে না।
- Block/Unblock আর Tournament status control: `renderActions` slot এ নিজের Step 1.14 widget বসাও।
- Notification table না থাকলে notification চুপচাপ skip হয়।
- Evidence upload নেই (শুধু লেখা)।

## Optional: GitHub Actions এ check
```yaml
- uses: subosito/flutter-action@v2
  with: { channel: stable }
- run: flutter pub get
- run: flutter analyze lib/features/safety
- run: flutter test test/features/safety
```
