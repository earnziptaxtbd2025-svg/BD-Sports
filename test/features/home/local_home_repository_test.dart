import 'package:bd_sports/core/l10n/app_language.dart';
import 'package:bd_sports/core/location/area_location.dart';
import 'package:bd_sports/core/location/district.dart';
import 'package:bd_sports/core/tournament/tournament_enums.dart' as core;
import 'package:bd_sports/features/home/data/local_home_repository.dart';
import 'package:bd_sports/features/home/domain/location.dart';
import 'package:bd_sports/features/home/domain/tournament.dart' as home;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('published and registration statuses show as upcoming on Home', () {
    for (final status in <core.TournamentStatus>[
      core.TournamentStatus.published,
      core.TournamentStatus.registrationOpen,
      core.TournamentStatus.registrationClosed,
    ]) {
      expect(LocalHomeRepository.statusOf(status), home.TournamentStatus.upcoming);
    }
    expect(
      LocalHomeRepository.statusOf(core.TournamentStatus.ongoing),
      home.TournamentStatus.ongoing,
    );
  });

  test('draft, pending, completed and cancelled never show on Home', () {
    for (final status in <core.TournamentStatus>[
      core.TournamentStatus.draft,
      core.TournamentStatus.pendingApproval,
      core.TournamentStatus.completed,
      core.TournamentStatus.cancelled,
    ]) {
      expect(LocalHomeRepository.statusOf(status).isHomeVisible, isFalse);
    }
  });

  test('registration follows the tournament status', () {
    expect(
      LocalHomeRepository.registrationOf(core.TournamentStatus.registrationOpen),
      home.RegistrationStatus.open,
    );
    expect(
      LocalHomeRepository.registrationOf(core.TournamentStatus.registrationClosed),
      home.RegistrationStatus.closed,
    );
  });

  test('profile location keeps the district code and the typed upazila', () {
    final district = Districts.byCode('rangpur');
    final area = AreaLocation(
      district: district,
      division: district?.division,
      upazila: ' Rangpur  Sadar ',
    );
    final profile = LocalHomeRepository.profileLocation(area, AppLanguage.english);
    expect(profile?.district?.id, 'rangpur');
    expect(profile?.upazila?.id, 'rangpur|rangpur sadar');
    expect(profile?.union, isNull);
  });

  test('no district means no profile location', () {
    expect(
      LocalHomeRepository.profileLocation(const AreaLocation(), AppLanguage.english),
      isNull,
    );
    expect(LocalHomeRepository.profileLocation(null, AppLanguage.english), isNull);
  });

  test('the same typed name written differently gives the same area id', () {
    expect(
      LocalHomeRepository.areaId('rangpur', 'Rangpur Sadar'),
      LocalHomeRepository.areaId('rangpur', '  rangpur   sadar '),
    );
    expect(
      LocalHomeRepository.areaId('rangpur', 'Sadar'),
      isNot(LocalHomeRepository.areaId('dhaka', 'Sadar')),
    );
  });

  test('nationwide asks for no area', () {
    expect(LocationQuery.nationwide.isNationwide, isTrue);
  });
}
