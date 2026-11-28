// Port of test/security.test.js. The HTTP server does not exist in the mobile app,
// so the same rules are verified directly against the service functions.
import 'package:bd_sports_cricket_points_table/core/app_error.dart';
import 'package:bd_sports_cricket_points_table/data/setup.dart' as s;
import 'package:bd_sports_cricket_points_table/service.dart' as svc;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Matcher appError(int status, [String? code]) => throwsA(isA<AppError>()
    .having((e) => e.status, 'status', status)
    .having((e) => e.code, 'code', code ?? isA<String>()));

void main() {
  test('TEST 14 — unauthorized access cannot modify standings', () {
    final w = world();
    final m = w.match('Alpha', 'Bravo');
    s.createUser(w.db, name: 'Fan', role: 'user', token: 'fan');
    s.createUser(w.db, name: 'Other Org', role: 'organizer', token: 'other');
    const body = {'resultType': 'abandoned'};
    Object? put(String? header) => svc.submitResult(
        w.db, svc.authenticate(w.db, header), w.tid, m, body);

    expect(() => put(null), appError(401));                 // anonymous
    expect(() => put('Bearer fan'), appError(403));          // ordinary user
    expect(() => put('Bearer other'), appError(403));        // another tournament's organizer
    expect(() => put('Bearer bogus'), appError(401));
    expect(() => svc.revertResult(w.db, svc.authenticate(w.db, null), w.tid, m),
        appError(401));
    expect(
        () => svc.recalculate(w.db, svc.authenticate(w.db, 'Bearer fan'), w.tid),
        appError(403));
    expect(w.row('Alpha').mp, 0);

    // organizer of this tournament succeeds
    final ok = put('Bearer org') as svc.SubmitOutcome;
    expect(ok.unchanged, isFalse);

    // computed values are rejected, even for admin
    expect(
        () => svc.submitResult(w.db, svc.authenticate(w.db, 'Bearer adm'), w.tid,
            m, {'resultType': 'abandoned', 'nrr': 5}),
        appError(400, 'CLIENT_VALUES_REJECTED'));

    // public read, no token
    final pub = svc.getStandings(w.db, w.tid, null);
    expect(pub.groups[0].rows.firstWhere((r) => r.team == 'Alpha').a, 1);
    expect(() => svc.getStandings(w.db, 999, null), appError(404));
    final team = svc.getTeamDetail(w.db, w.tid, w.team['Alpha']!);
    expect(team.history[0].result, 'A');

    // service-level: missing actor
    expect(() => svc.submitResult(w.db, null, w.tid, m, {'resultType': 'abandoned'}),
        appError(401, 'UNAUTHENTICATED'));
  });
}
