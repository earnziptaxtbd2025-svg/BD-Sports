import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/auth_providers.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/auth/division.dart';
import 'package:bd_sports/core/auth/sports_role.dart';
import 'package:bd_sports/core/auth/user_store.dart';
import 'package:bd_sports/core/l10n/app_language.dart';
import 'package:bd_sports/core/location/area_location.dart';
import 'package:bd_sports/core/location/district.dart';
import 'package:bd_sports/core/location/ground_location.dart';
import 'package:bd_sports/core/location/map_pin.dart';
import 'package:bd_sports/core/location/maps_link.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final banglaLetter = RegExp(r'[\u0980-\u09FF]');

  group('districts', () {
    test('there are 64 districts with different codes', () {
      expect(Districts.all, hasLength(64));
      expect(Districts.all.map((d) => d.code).toSet(), hasLength(64));
    });

    test('each division has its known number of districts', () {
      const expected = <Division, int>{
        Division.dhaka: 13,
        Division.chattogram: 11,
        Division.rajshahi: 8,
        Division.khulna: 10,
        Division.barishal: 6,
        Division.sylhet: 4,
        Division.rangpur: 8,
        Division.mymensingh: 4,
      };
      for (final entry in expected.entries) {
        expect(Districts.of(entry.key), hasLength(entry.value), reason: entry.key.name);
      }
    });

    test('every district has an English name and a Bangla name', () {
      for (final district in Districts.all) {
        expect(district.en.trim(), isNotEmpty, reason: district.code);
        expect(banglaLetter.hasMatch(district.bn), isTrue, reason: district.code);
        expect(banglaLetter.hasMatch(district.en), isFalse, reason: district.code);
        expect(district.code, matches(RegExp(r'^[a-z_]+$')), reason: district.code);
      }
    });

    test('a district can be found by its code', () {
      expect(Districts.byCode('cumilla')?.division, Division.chattogram);
      expect(Districts.byCode('dinajpur')?.labelFor(AppLanguage.bangla), 'দিনাজপুর');
      expect(Districts.byCode('nowhere'), isNull);
      expect(Districts.byCode(null), isNull);
    });
  });

  group('AreaLocation', () {
    final dinajpur = Districts.byCode('dinajpur')!;
    final dhaka = Districts.byCode('dhaka')!;

    const village = AreaLocation(
      division: Division.rangpur,
      kind: AreaKind.village,
      upazila: 'Birampur',
      union: 'Jotbani',
      village: 'Dakkhin Para',
      details: 'Near the mosque',
    );

    final city = AreaLocation(
      division: Division.dhaka,
      district: dhaka,
      kind: AreaKind.city,
      city: 'Dhaka North City Corporation',
      thana: 'Gulshan',
      ward: '19',
      area: 'Banani',
      road: '5',
      house: '12/A',
    );

    test('an empty area is empty', () {
      expect(const AreaLocation().isEmpty, isTrue);
      expect(const AreaLocation(village: ' ').isEmpty, isTrue);
      expect(const AreaLocation(division: Division.dhaka).isEmpty, isFalse);
      expect(const AreaLocation(road: '5').isEmpty, isFalse);
    });

    test('choosing a district fills in its division', () {
      final area = const AreaLocation().withDistrict(dinajpur);
      expect(area.division, Division.rangpur);
      expect(area.district, dinajpur);
    });

    test('a district of another division does not stay when the division changes', () {
      final area = const AreaLocation().withDistrict(dinajpur).withDivision(Division.dhaka);
      expect(area.division, Division.dhaka);
      expect(area.district, isNull);
    });

    test('the same division keeps the district', () {
      final area = const AreaLocation().withDistrict(dinajpur).withDivision(Division.rangpur);
      expect(area.district, dinajpur);
    });

    test('the division and the district can be cleared', () {
      final area = const AreaLocation().withDistrict(dinajpur);
      expect(area.withDistrict(null).district, isNull);
      expect(area.withDistrict(null).division, Division.rangpur);
      expect(area.withDivision(null).division, isNull);
      expect(area.withDivision(null).district, isNull);
    });

    test('typed parts stay when the district changes', () {
      final area = village.withDistrict(dinajpur).withDistrict(dhaka);
      expect(area.upazila, 'Birampur');
    });

    test('a village summary goes from the smallest place to the biggest', () {
      final area = village.withDistrict(dinajpur);
      expect(
        area.summary(AppLanguage.english),
        'Near the mosque, Dakkhin Para, Jotbani, Birampur, Dinajpur, Rangpur',
      );
      expect(
        area.summary(AppLanguage.bangla),
        'Near the mosque, Dakkhin Para, Jotbani, Birampur, দিনাজপুর, রংপুর',
      );
    });

    test('a city summary has house, road, area, ward, thana and city', () {
      expect(
        city.summary(AppLanguage.english),
        'House 12/A, Road 5, Banani, Ward 19, Gulshan, Dhaka North City Corporation, Dhaka',
      );
      expect(
        city.summary(AppLanguage.bangla),
        'বাড়ি 12/A, রোড 5, Banani, ওয়ার্ড 19, Gulshan, Dhaka North City Corporation, ঢাকা',
      );
    });

    test('the parts of the other kind are not shown', () {
      final area = city.copyWith(village: 'Ignored', union: 'Ignored');
      expect(area.summary(AppLanguage.english), isNot(contains('Ignored')));
      final inVillage = village.copyWith(city: 'Ignored', road: '9');
      expect(inVillage.summary(AppLanguage.english), isNot(contains('Ignored')));
      expect(inVillage.summary(AppLanguage.english), isNot(contains('Road')));
    });

    test('only numbers get a label, other text stays as typed', () {
      String road(String value) => AreaLocation(kind: AreaKind.city, road: value)
          .summary(AppLanguage.english);
      expect(road('5'), 'Road 5');
      expect(road('5-B'), 'Road 5-B');
      expect(road('12/A'), 'Road 12/A');
      expect(road('Road 5'), 'Road 5');
      expect(road('Main Road'), 'Main Road');
      expect(road('  7  '), 'Road 7');
    });

    test('Bangla numbers get a label too', () {
      expect(
        const AreaLocation(kind: AreaKind.city, ward: '১২').summary(AppLanguage.bangla),
        'ওয়ার্ড ১২',
      );
    });

    test('a repeated name is shown once', () {
      expect(
        AreaLocation(division: Division.dhaka, district: dhaka).summary(AppLanguage.english),
        'Dhaka',
      );
    });

    test('empty parts are left out of the summary', () {
      expect(
        const AreaLocation(division: Division.sylhet).summary(AppLanguage.english),
        'Sylhet',
      );
      expect(const AreaLocation().summary(AppLanguage.english), '');
    });

    test('a village and a city area survive saving and reading back', () {
      final savedVillage = village.withDistrict(dinajpur);
      expect(AreaLocation.fromJson(savedVillage.toJson()), savedVillage);
      expect(AreaLocation.fromJson(city.toJson()), city);
      expect(AreaLocation.fromJson(city.toJson())?.kind, AreaKind.city);
    });

    test('an area saved by an earlier version is still understood', () {
      final area = AreaLocation.fromJson(<String, Object?>{
        'district': 'dinajpur',
        'upazila': <String, Object?>{'en': 'Birampur', 'bn': 'বিরামপুর'},
        'village': 'Dakkhin Para',
      });
      expect(area?.upazila, 'Birampur');
      expect(area?.division, Division.rangpur);
      expect(area?.kind, AreaKind.village);
    });

    test('nothing in it, or damaged data, gives null', () {
      expect(AreaLocation.fromJson(const AreaLocation().toJson()), isNull);
      expect(AreaLocation.fromJson('x'), isNull);
      expect(AreaLocation.fromJson(null), isNull);
    });

    test('an unknown kind falls back to village', () {
      expect(AreaKind.fromCode('nonsense'), AreaKind.village);
      expect(AreaKind.fromCode(null), AreaKind.village);
      expect(AreaKind.fromCode('city'), AreaKind.city);
    });

    test('equal areas are equal', () {
      expect(village == village.copyWith(), isTrue);
      expect(village == village.copyWith(road: 'x'), isFalse);
      expect(village.hashCode, village.copyWith().hashCode);
    });
  });

  group('MapPin', () {
    test('a point inside Bangladesh is accepted', () {
      expect(MapPin.tryCreate(25.74389, 89.27522), isNotNull);
      expect(MapPin.tryCreate(23.685, 90.3563), isNotNull);
    });

    test('a point outside Bangladesh, or not a number, is refused', () {
      expect(MapPin.tryCreate(51.5, -0.12), isNull); // London
      expect(MapPin.tryCreate(0, 0), isNull);
      expect(MapPin.tryCreate(double.nan, 90), isNull);
      expect(MapPin.tryCreate(25, double.infinity), isNull);
    });

    test('the link and the text', () {
      const pin = MapPin(25.74389, 89.27522);
      expect(pin.mapsUrl, 'https://www.google.com/maps/search/?api=1&query=25.74389,89.27522');
      expect(pin.coordinatesText, '25.74389, 89.27522');
    });

    test('a pin survives saving', () {
      const pin = MapPin(25.74389, 89.27522);
      expect(MapPin.fromJson(pin.toJson()), pin);
      expect(MapPin.fromJson(<String, Object?>{'lat': 1, 'lng': 2}), isNull);
      expect(MapPin.fromJson('x'), isNull);
    });
  });

  group('MapsLink', () {
    test('Google Maps links are accepted', () {
      for (final link in <String>[
        'https://maps.app.goo.gl/AbCdEf123',
        'https://goo.gl/maps/AbCdEf',
        'https://www.google.com/maps/place/Rangpur+Stadium/@25.74389,89.27522,17z',
        'https://google.com/maps?q=25.74389,89.27522',
        'https://maps.google.com/?q=25.74389,89.27522',
        'https://www.google.com.bd/maps/@25.7,89.2,15z',
        '  https://maps.app.goo.gl/AbCdEf123  ',
      ]) {
        expect(MapsLink.parse(link), isNotNull, reason: link);
      }
    });

    test('other links are refused', () {
      for (final link in <String>[
        'http://maps.app.goo.gl/AbCdEf',
        'https://evil.example.com/maps',
        'https://www.google.com/search?q=maps',
        'https://google.com.evil.com/maps',
        'javascript:alert(1)',
        'ftp://maps.google.com/',
        'not a link',
        '',
        '   ',
      ]) {
        expect(MapsLink.parse(link), isNull, reason: link);
      }
    });

    test('a very long link is refused', () {
      expect(MapsLink.parse('https://maps.app.goo.gl/${'a' * 2100}'), isNull);
    });

    test('an empty field is acceptable, a bad link is not', () {
      expect(MapsLink.isAcceptable(null), isTrue);
      expect(MapsLink.isAcceptable(''), isTrue);
      expect(MapsLink.isAcceptable('https://maps.app.goo.gl/x'), isTrue);
      expect(MapsLink.isAcceptable('https://example.com'), isFalse);
    });

    test('the point is read from the usual link forms', () {
      const expected = MapPin(25.74389, 89.27522);
      for (final link in <String>[
        'https://www.google.com/maps/@25.74389,89.27522,17z',
        'https://www.google.com/maps/place/Rangpur+Stadium/@25.74389,89.27522,17z/data=!3m1',
        'https://www.google.com/maps?q=25.74389,89.27522',
        'https://www.google.com/maps?q=25.74389%2C89.27522',
        'https://maps.google.com/?ll=25.74389,89.27522&z=15',
        'https://www.google.com/maps/search/?api=1&query=25.74389,89.27522',
        'https://www.google.com/maps/place/X/data=!4m5!3m4!1s0x0:0x0!8m2!3d25.74389!4d89.27522',
        'https://www.google.com/maps/place/25.74389,89.27522',
      ]) {
        expect(MapsLink.pinFrom(link), expected, reason: link);
      }
    });

    test('a short link hides the point', () {
      expect(MapsLink.pinFrom('https://maps.app.goo.gl/AbCdEf123'), isNull);
    });

    test('a point outside Bangladesh is not used', () {
      expect(MapsLink.pinFrom('https://www.google.com/maps/@51.5,-0.12,15z'), isNull);
    });

    test('a bad link gives no point', () {
      expect(MapsLink.pinFrom('https://example.com/@25.7,89.2'), isNull);
      expect(MapsLink.pinFrom(null), isNull);
    });
  });

  group('GroundLocation', () {
    test('empty when nothing is given', () {
      expect(const GroundLocation().isEmpty, isTrue);
      expect(const GroundLocation(name: 'Stadium').isEmpty, isFalse);
    });

    test('the pasted link is opened first, then the pin', () {
      const pin = MapPin(25.74389, 89.27522);
      const link = 'https://maps.app.goo.gl/AbCdEf';
      expect(const GroundLocation(pin: pin, mapsLink: link).openUrl, link);
      expect(const GroundLocation(pin: pin).openUrl, pin.mapsUrl);
      expect(const GroundLocation(name: 'x').openUrl, isNull);
    });

    test('a bad link is never opened', () {
      expect(
        const GroundLocation(mapsLink: 'https://evil.example.com').openUrl,
        isNull,
      );
    });

    test('copyWith can remove the pin', () {
      const ground = GroundLocation(name: 'A', pin: MapPin(25.7, 89.2));
      expect(ground.copyWith(clearPin: true).pin, isNull);
      expect(ground.copyWith(name: 'B').pin, ground.pin);
    });

    test('a ground survives saving, and a bad saved link is dropped', () {
      const ground = GroundLocation(
        name: 'Rangpur Stadium',
        pin: MapPin(25.74389, 89.27522),
        mapsLink: 'https://maps.app.goo.gl/AbCdEf',
      );
      expect(GroundLocation.fromJson(ground.toJson()), ground);

      final damaged = GroundLocation.fromJson(<String, Object?>{
        'name': 'X',
        'link': 'https://evil.example.com',
      });
      expect(damaged?.mapsLink, '');
      expect(GroundLocation.fromJson(const GroundLocation().toJson()), isNull);
    });
  });

  group('profile with an area', () {
    late SharedPreferences prefs;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider).verify('01712345678', '123456');
    });

    final area = const AreaLocation()
        .withDistrict(Districts.byCode('dinajpur'))
        .copyWith(upazila: 'Birampur', village: 'Dakkhin Para');

    test('the user keeps the area and its division', () async {
      await container.read(profileControllerProvider).save(
            name: 'Ali',
            division: null,
            role: SportsRole.player,
            area: area,
            areaChanged: true,
          );
      final user = container.read(currentUserProvider)!;
      expect(user.area, area);
      expect(user.division, Division.rangpur);
    });

    test('the area is saved on the phone', () async {
      await container.read(profileControllerProvider).save(
            name: 'Ali',
            division: null,
            role: SportsRole.player,
            area: area,
            areaChanged: true,
          );
      final id = container.read(currentUserProvider)!.id;
      expect(container.read(userStoreProvider).loadProfile(id)?.area, area);
    });

    test('an area that was not changed stays', () async {
      final controller = container.read(profileControllerProvider);
      await controller.save(
        name: 'Ali',
        division: null,
        role: SportsRole.player,
        area: area,
        areaChanged: true,
      );
      await controller.save(name: 'Ali B', division: Division.dhaka, role: SportsRole.player);
      final user = container.read(currentUserProvider)!;
      expect(user.area, area);
    });

    test('the area can be cleared', () async {
      final controller = container.read(profileControllerProvider);
      await controller.save(
        name: 'Ali',
        division: null,
        role: SportsRole.player,
        area: area,
        areaChanged: true,
      );
      await controller.save(
        name: 'Ali',
        division: null,
        role: SportsRole.player,
        area: null,
        areaChanged: true,
      );
      final user = container.read(currentUserProvider)!;
      expect(user.area, isNull);
      expect(user.division, isNull);
    });

    test('an old saved profile without an area still reads', () {
      final user = AppUser.fromJson(<String, Object?>{'id': 'a', 'name': 'Ali'});
      expect(user, isNotNull);
      expect(user!.area, isNull);
    });
  });
}
