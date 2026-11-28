import 'package:bd_sports/core/auth/division.dart';
import 'package:bd_sports/core/location/area_location.dart';
import 'package:bd_sports/core/location/district.dart';
import 'package:bd_sports/core/location/ground_location.dart';
import 'package:bd_sports/core/location/map_pin.dart';
import 'package:bd_sports/core/location/map_providers.dart';
import 'package:bd_sports/core/location/map_view_factory.dart';
import 'package:bd_sports/core/location/url_opener.dart';
import 'package:bd_sports/core/theme/app_theme.dart';
import 'package:bd_sports/core/widgets/ground_location_field.dart';
import 'package:bd_sports/core/widgets/location_picker_field.dart';
import 'package:bd_sports/core/widgets/neon_dropdown_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A map that draws nothing real. [preview] is a marker box, and [picker] has two
/// buttons that pretend the person moved the map to a place in or outside Bangladesh.
class _FakeMaps implements MapViewFactory {
  @override
  Widget preview(MapPin pin) => const SizedBox(key: Key('fake_preview'), height: 20);

  @override
  Widget picker({
    required MapPin? start,
    required void Function(double latitude, double longitude) onMoved,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => onMoved(25.7, 89.2),
            child: const Text('move inside'),
          ),
          TextButton(
            onPressed: () => onMoved(10, 10),
            child: const Text('move outside'),
          ),
        ],
      ),
    );
  }
}

class _FakeOpener implements UrlOpener {
  final List<String> opened = <String>[];
  bool result = true;

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return result;
  }
}

Widget host(Widget child, {List<Override> overrides = const <Override>[]}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.neonNight(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );
}

void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('LocationPickerField', () {
    /// A field that keeps its value, like a real form does.
    Widget holder(void Function(AreaLocation?) onResult, {AreaLocation? start}) {
      AreaLocation? area = start;
      return StatefulBuilder(
        builder: (context, setState) => LocationPickerField(
          value: area,
          onChanged: (value) {
            setState(() => area = value);
            onResult(value);
          },
        ),
      );
    }

    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.text('Choose your area'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows a hint, and opens the location screen', (tester) async {
      tall(tester);
      await tester.pumpWidget(host(holder((_) {})));
      expect(find.text('Choose your area'), findsOneWidget);

      await open(tester);
      expect(find.text('Select location'), findsOneWidget);
    });

    testWidgets('a village address: lists for division and district, typed for the rest',
        (tester) async {
      tall(tester);
      AreaLocation? result;
      await tester.pumpWidget(host(holder((value) => result = value)));
      await open(tester);

      await tapText(tester, 'Choose your division');
      await tapText(tester, 'Rangpur');

      // Only the districts of the chosen division are offered.
      await tapText(tester, 'Choose district');
      expect(find.text('Dinajpur'), findsOneWidget);
      expect(find.text('Dhaka'), findsNothing);
      await tapText(tester, 'Dinajpur');

      await tester.enterText(find.byType(TextFormField).at(0), 'Birampur');
      await tester.enterText(find.byType(TextFormField).at(1), 'Jotbani');
      await tester.enterText(find.byType(TextFormField).at(2), 'Dakkhin Para');
      await tester.enterText(find.byType(TextFormField).at(3), 'Near the mosque');
      await tapText(tester, 'Confirm location');

      expect(result?.kind, AreaKind.village);
      expect(result?.district?.code, 'dinajpur');
      expect(result?.upazila, 'Birampur');
      expect(result?.union, 'Jotbani');
      expect(result?.village, 'Dakkhin Para');
      expect(
        find.text('Near the mosque, Dakkhin Para, Jotbani, Birampur, Dinajpur, Rangpur'),
        findsOneWidget,
      );
    });

    testWidgets('a city address has thana, ward, area, road and house number',
        (tester) async {
      tall(tester);
      AreaLocation? result;
      await tester.pumpWidget(host(holder((value) => result = value)));
      await open(tester);

      await tapText(tester, 'Choose district');
      await tapText(tester, 'Dhaka');
      await tapText(tester, 'City or town'); // the tab

      await tester.enterText(find.byType(TextFormField).at(0), 'Dhaka North City Corporation');
      await tester.enterText(find.byType(TextFormField).at(1), 'Gulshan');
      await tester.enterText(find.byType(TextFormField).at(2), '19');
      await tester.enterText(find.byType(TextFormField).at(3), 'Banani');
      await tester.enterText(find.byType(TextFormField).at(4), '5');
      await tester.enterText(find.byType(TextFormField).at(5), '12/A');
      await tapText(tester, 'Confirm location');

      expect(result?.kind, AreaKind.city);
      expect(result?.thana, 'Gulshan');
      expect(result?.road, '5');
      expect(result?.house, '12/A');
      expect(
        find.text('House 12/A, Road 5, Banani, Ward 19, Gulshan, Dhaka North City Corporation, Dhaka'),
        findsOneWidget,
      );
    });

    testWidgets('the parts of the other kind are not kept', (tester) async {
      tall(tester);
      AreaLocation? result;
      await tester.pumpWidget(host(holder((value) => result = value)));
      await open(tester);

      await tapText(tester, 'Choose district');
      await tapText(tester, 'Dinajpur');
      await tester.enterText(find.byType(TextFormField).at(2), 'Dakkhin Para');
      await tapText(tester, 'City or town'); // switch to a city
      await tapText(tester, 'Confirm location');

      expect(result?.kind, AreaKind.city);
      expect(result?.village, '');
    });

    testWidgets('choosing a district first fills in the division', (tester) async {
      tall(tester);
      AreaLocation? result;
      await tester.pumpWidget(host(holder((value) => result = value)));
      await open(tester);

      await tapText(tester, 'Choose district');
      // All 64 districts: a search box is shown.
      await tester.enterText(find.byType(TextField).last, 'dinaj');
      await tester.pumpAndSettle();
      expect(find.text('Rangpur'), findsNothing);
      await tapText(tester, 'Dinajpur');

      expect(find.text('Rangpur'), findsOneWidget); // the division, filled in
      await tapText(tester, 'Confirm location');
      expect(result?.division?.name, 'rangpur');
    });

    testWidgets('the search says when nothing matches', (tester) async {
      tall(tester);
      await tester.pumpWidget(host(holder((_) {})));
      await open(tester);

      await tapText(tester, 'Choose district');
      await tester.enterText(find.byType(TextField).last, 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('Nothing found'), findsOneWidget);
    });

    testWidgets('confirm needs at least a division', (tester) async {
      tall(tester);
      AreaLocation? result;
      await tester.pumpWidget(host(holder((value) => result = value)));
      await open(tester);

      await tester.tap(find.text('Confirm location'));
      await tester.pumpAndSettle();
      expect(find.text('Select location'), findsOneWidget); // still open
      expect(result, isNull);
    });

    testWidgets('an opened area keeps what was typed', (tester) async {
      tall(tester);
      final start = const AreaLocation(
        division: Division.sylhet,
        kind: AreaKind.city,
        road: '7',
        details: 'Near the market',
      );
      await tester.pumpWidget(host(holder((_) {}, start: start)));
      await tester.tap(find.text('Near the market, Road 7, Sylhet'));
      await tester.pumpAndSettle();

      expect(find.text('7'), findsOneWidget);
      expect(find.text('Near the market'), findsOneWidget);
    });

    testWidgets('Clear removes the area', (tester) async {
      tall(tester);
      AreaLocation? result = const AreaLocation(village: 'x');
      var calls = 0;
      final start = const AreaLocation().withDistrict(Districts.byCode('dinajpur'));
      await tester.pumpWidget(
        host(
          holder((value) {
            result = value;
            calls++;
          }, start: start),
        ),
      );
      expect(find.text('Dinajpur, Rangpur'), findsOneWidget);

      await tester.tap(find.text('Dinajpur, Rangpur'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Clear');

      expect(calls, 1);
      expect(result, isNull);
      expect(find.text('Choose your area'), findsOneWidget);
    });

    testWidgets('closing the screen changes nothing', (tester) async {
      tall(tester);
      var calls = 0;
      await tester.pumpWidget(host(holder((_) => calls++)));
      await open(tester);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('Choose your area'), findsOneWidget);
    });
  });

  group('NeonDropdownField search', () {
    testWidgets('a long list has a search box that filters it', (tester) async {
      tall(tester);
      await tester.pumpWidget(
        host(
          NeonDropdownField<int>(
            label: 'Number',
            hint: 'Pick',
            items: [for (var i = 1; i <= 15; i++) (i, 'Item $i')],
            onChanged: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(find.text('Search...'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Item 15');
      await tester.pumpAndSettle();
      expect(find.text('Item 15'), findsOneWidget);
      expect(find.text('Item 3'), findsNothing);
    });

    testWidgets('a short list has no search box', (tester) async {
      tall(tester);
      await tester.pumpWidget(
        host(
          NeonDropdownField<int>(
            label: 'Number',
            hint: 'Pick',
            items: [for (var i = 1; i <= 3; i++) (i, 'Item $i')],
            onChanged: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(find.text('Search...'), findsNothing);
    });
  });

  group('GroundLocationField', () {
    const fullLink =
        'https://www.google.com/maps/place/Rangpur+Stadium/@25.74389,89.27522,17z';

    Widget ground({
      required GlobalKey<FormState> formKey,
      required void Function(GroundLocation) onChanged,
      GroundLocation start = const GroundLocation(),
    }) {
      return Form(
        key: formKey,
        child: GroundLocationField(value: start, onChanged: onChanged),
      );
    }

    testWidgets('a pasted link with a point places the pin, and Open in Maps works',
        (tester) async {
      tall(tester);
      final opener = _FakeOpener();
      GroundLocation? latest;
      await tester.pumpWidget(
        host(
          ground(formKey: GlobalKey<FormState>(), onChanged: (v) => latest = v),
          overrides: [urlOpenerProvider.overrideWithValue(opener)],
        ),
      );

      expect(find.text('Open in Maps'), findsNothing);
      await tester.enterText(find.byType(TextFormField).at(1), fullLink);
      await tester.pump();

      expect(find.text('25.74389, 89.27522'), findsOneWidget);
      expect(latest?.pin?.latitude, 25.74389);
      expect(find.text('Open in Maps'), findsOneWidget);

      await tester.tap(find.text('Open in Maps'));
      await tester.pump();
      expect(opener.opened, <String>[fullLink]);
    });

    testWidgets('a short link can be opened but has no point', (tester) async {
      tall(tester);
      final opener = _FakeOpener();
      GroundLocation? latest;
      await tester.pumpWidget(
        host(
          ground(formKey: GlobalKey<FormState>(), onChanged: (v) => latest = v),
          overrides: [urlOpenerProvider.overrideWithValue(opener)],
        ),
      );

      await tester.enterText(find.byType(TextFormField).at(1), 'https://maps.app.goo.gl/AbCdEf');
      await tester.pump();
      expect(latest?.pin, isNull);
      expect(find.text('Open in Maps'), findsOneWidget);

      await tester.tap(find.text('Open in Maps'));
      await tester.pump();
      expect(opener.opened, <String>['https://maps.app.goo.gl/AbCdEf']);
    });

    testWidgets('a link that is not from Google Maps is refused', (tester) async {
      tall(tester);
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(host(ground(formKey: key, onChanged: (_) {})));

      await tester.enterText(find.byType(TextFormField).at(1), 'https://evil.example.com/x');
      expect(key.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.textContaining('Paste a link from Google Maps'), findsOneWidget);
      expect(find.text('Open in Maps'), findsNothing);
    });

    testWidgets('an empty link is fine', (tester) async {
      tall(tester);
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(host(ground(formKey: key, onChanged: (_) {})));
      expect(key.currentState!.validate(), isTrue);
    });

    testWidgets('a message appears if Maps cannot be opened', (tester) async {
      tall(tester);
      final opener = _FakeOpener()..result = false;
      await tester.pumpWidget(
        host(
          ground(formKey: GlobalKey<FormState>(), onChanged: (_) {}),
          overrides: [urlOpenerProvider.overrideWithValue(opener)],
        ),
      );
      await tester.enterText(find.byType(TextFormField).at(1), fullLink);
      await tester.pump();

      await tester.tap(find.text('Open in Maps'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Could not open Maps.'), findsOneWidget);
    });

    testWidgets('the name is reported', (tester) async {
      tall(tester);
      GroundLocation? latest;
      await tester.pumpWidget(
        host(ground(formKey: GlobalKey<FormState>(), onChanged: (v) => latest = v)),
      );
      await tester.enterText(find.byType(TextFormField).at(0), 'Rangpur Stadium');
      expect(latest?.name, 'Rangpur Stadium');
    });

    testWidgets('without the map set up there is no pick button', (tester) async {
      tall(tester);
      await tester.pumpWidget(host(ground(formKey: GlobalKey<FormState>(), onChanged: (_) {})));
      expect(find.text('Pick on map'), findsNothing);
    });

    group('with the map set up', () {
      final maps = <Override>[mapViewFactoryProvider.overrideWithValue(_FakeMaps())];

      testWidgets('picks a spot on the map', (tester) async {
        tall(tester);
        GroundLocation? latest;
        await tester.pumpWidget(
          host(
            ground(formKey: GlobalKey<FormState>(), onChanged: (v) => latest = v),
            overrides: maps,
          ),
        );
        expect(find.byKey(const Key('fake_preview')), findsNothing);

        await tester.tap(find.text('Pick on map'));
        await tester.pumpAndSettle();
        expect(find.text('Use this spot'), findsOneWidget);
        expect(find.text('Move the map until the pin is on the ground.'), findsOneWidget);

        await tester.tap(find.text('move inside'));
        await tester.pump();
        await tester.tap(find.text('Use this spot'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('fake_preview')), findsOneWidget);
        expect(find.text('25.70000, 89.20000'), findsOneWidget);
        expect(latest?.pin?.latitude, 25.7);
        expect(find.text('Change'), findsOneWidget);
        expect(find.text('Remove pin'), findsOneWidget);
      });

      testWidgets('Use this spot waits until the map was moved', (tester) async {
        tall(tester);
        await tester.pumpWidget(
          host(ground(formKey: GlobalKey<FormState>(), onChanged: (_) {}), overrides: maps),
        );
        await tester.tap(find.text('Pick on map'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Use this spot'));
        await tester.pumpAndSettle();
        expect(find.text('Use this spot'), findsOneWidget); // still open
        expect(find.byKey(const Key('fake_preview')), findsNothing);
      });

      testWidgets('a spot outside Bangladesh is refused', (tester) async {
        tall(tester);
        GroundLocation? latest;
        await tester.pumpWidget(
          host(
            ground(formKey: GlobalKey<FormState>(), onChanged: (v) => latest = v),
            overrides: maps,
          ),
        );
        await tester.tap(find.text('Pick on map'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('move outside'));
        await tester.pump();
        await tester.tap(find.text('Use this spot'));
        await tester.pump();

        expect(find.text('This spot is outside Bangladesh. Move the map.'), findsOneWidget);
        expect(find.text('Use this spot'), findsOneWidget); // still open
        expect(latest, isNull);
      });

      testWidgets('closing the map keeps what was there', (tester) async {
        tall(tester);
        await tester.pumpWidget(
          host(ground(formKey: GlobalKey<FormState>(), onChanged: (_) {}), overrides: maps),
        );
        await tester.tap(find.text('Pick on map'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Pick on map'), findsOneWidget);
      });

      testWidgets('the pin can be removed', (tester) async {
        tall(tester);
        GroundLocation? latest;
        await tester.pumpWidget(
          host(
            ground(
              formKey: GlobalKey<FormState>(),
              onChanged: (v) => latest = v,
              start: const GroundLocation(pin: MapPin(25.7, 89.2)),
            ),
            overrides: maps,
          ),
        );
        expect(find.byKey(const Key('fake_preview')), findsOneWidget);

        await tester.tap(find.text('Remove pin'));
        await tester.pump();
        expect(find.byKey(const Key('fake_preview')), findsNothing);
        expect(find.text('Pick on map'), findsOneWidget);
        expect(latest?.pin, isNull);
      });

      testWidgets('a pin from the map replaces a pasted link', (tester) async {
        tall(tester);
        GroundLocation? latest;
        await tester.pumpWidget(
          host(
            ground(
              formKey: GlobalKey<FormState>(),
              onChanged: (v) => latest = v,
              start: const GroundLocation(mapsLink: 'https://maps.app.goo.gl/AbCdEf'),
            ),
            overrides: maps,
          ),
        );
        expect(find.text('https://maps.app.goo.gl/AbCdEf'), findsOneWidget);

        await tester.tap(find.text('Pick on map'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('move inside'));
        await tester.pump();
        await tester.tap(find.text('Use this spot'));
        await tester.pumpAndSettle();

        expect(find.text('https://maps.app.goo.gl/AbCdEf'), findsNothing);
        expect(latest?.mapsLink, '');
        expect(latest?.pin?.longitude, 89.2);
      });
    });
  });
}
