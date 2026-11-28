import '../auth/division.dart';
import '../l10n/app_language.dart';
import 'district.dart';

/// Whether the address is in a village or in a city or town. They have different
/// parts: a village has upazila, union and village name. A city or town has thana, ward,
/// area, road and house number.
enum AreaKind {
  village,
  city;

  /// Reads a saved value. Anything unknown gives [village].
  static AreaKind fromCode(String? code) {
    for (final kind in AreaKind.values) {
      if (kind.name == code) {
        return kind;
      }
    }
    return AreaKind.village;
  }
}

/// Where something is. The division and the district are chosen from the built-in lists.
/// Everything else is typed by the person, so any village, town or road can be written.
///
/// Only the parts of the chosen [kind] are used. Every part is optional: the person may
/// stop at any level. Searches use the division and district, which are exact. The
/// typed parts are for people to read.
class AreaLocation {
  const AreaLocation({
    this.division,
    this.district,
    this.kind = AreaKind.village,
    // village
    this.upazila = '',
    this.union = '',
    this.village = '',
    // city or town
    this.city = '',
    this.thana = '',
    this.ward = '',
    this.area = '',
    this.road = '',
    this.house = '',
    // both
    this.details = '',
  });

  final Division? division;
  final District? district;
  final AreaKind kind;

  final String upazila;
  final String union;
  final String village;

  /// City corporation, pourashava or town name.
  final String city;
  final String thana;
  final String ward;

  /// Neighbourhood, for example Banani.
  final String area;
  final String road;
  final String house;

  /// Anything extra: "near the central mosque".
  final String details;

  bool get isEmpty =>
      division == null &&
      district == null &&
      <String>[upazila, union, village, city, thana, ward, area, road, house, details]
          .every((text) => text.trim().isEmpty);

  /// Choose a division. A district of another division does not stay.
  AreaLocation withDivision(Division? value) {
    if (value == division) {
      return this;
    }
    final keepDistrict = district != null && district!.division == value;
    return _copy(
      division: value,
      clearDivision: value == null,
      district: keepDistrict ? district : null,
      clearDistrict: !keepDistrict,
    );
  }

  /// Choose a district. The division follows the district.
  AreaLocation withDistrict(District? value) {
    if (value == district) {
      return this;
    }
    return _copy(
      division: value?.division ?? division,
      district: value,
      clearDistrict: value == null,
    );
  }

  AreaLocation copyWith({
    AreaKind? kind,
    String? upazila,
    String? union,
    String? village,
    String? city,
    String? thana,
    String? ward,
    String? area,
    String? road,
    String? house,
    String? details,
  }) {
    return _copy(
      kind: kind,
      upazila: upazila,
      union: union,
      village: village,
      city: city,
      thana: thana,
      ward: ward,
      area: area,
      road: road,
      house: house,
      details: details,
    );
  }

  AreaLocation _copy({
    Division? division,
    bool clearDivision = false,
    District? district,
    bool clearDistrict = false,
    AreaKind? kind,
    String? upazila,
    String? union,
    String? village,
    String? city,
    String? thana,
    String? ward,
    String? area,
    String? road,
    String? house,
    String? details,
  }) {
    return AreaLocation(
      division: clearDivision ? null : (division ?? this.division),
      district: clearDistrict ? null : (district ?? this.district),
      kind: kind ?? this.kind,
      upazila: upazila ?? this.upazila,
      union: union ?? this.union,
      village: village ?? this.village,
      city: city ?? this.city,
      thana: thana ?? this.thana,
      ward: ward ?? this.ward,
      area: area ?? this.area,
      road: road ?? this.road,
      house: house ?? this.house,
      details: details ?? this.details,
    );
  }

  // A number such as 12, 12A, 12/A, 5-B or a Bangla number. Such a value gets its label
  // in front ("Road 5"). Any other text is shown as typed.
  static final RegExp _numberLike = RegExp(
    r'^[0-9\u09E6-\u09EF][0-9\u09E6-\u09EFA-Za-z\u0980-\u09FF/\-]{0,9}$',
  );

  static String _label(String label, String value) {
    final text = value.trim();
    return _numberLike.hasMatch(text) ? '$label $text' : text;
  }

  /// One line, smallest place first. For a village: "Details, Village, Union, Upazila,
  /// District, Division". For a city: "House 12/A, Road 5, Area, Ward 19, Thana, City,
  /// District, Division". Empty parts and repeats ("Dhaka, Dhaka") are left out.
  String summary(AppLanguage language) {
    final bangla = language == AppLanguage.bangla;
    final house = bangla ? 'বাড়ি' : 'House';
    final road = bangla ? 'রোড' : 'Road';
    final ward = bangla ? 'ওয়ার্ড' : 'Ward';

    final parts = <String>[
      details.trim(),
      if (kind == AreaKind.village) ...<String>[
        village.trim(),
        union.trim(),
        upazila.trim(),
      ] else ...<String>[
        _label(house, this.house),
        _label(road, this.road),
        area.trim(),
        _label(ward, this.ward),
        thana.trim(),
        city.trim(),
      ],
      district?.labelFor(language) ?? '',
      division?.labelFor(language) ?? '',
    ];

    final result = <String>[];
    for (final part in parts) {
      if (part.isEmpty) {
        continue;
      }
      if (result.isNotEmpty && result.last.toLowerCase() == part.toLowerCase()) {
        continue;
      }
      result.add(part);
    }
    return result.join(', ');
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'division': division?.name,
        'district': district?.code,
        'kind': kind.name,
        'upazila': upazila,
        'union': union,
        'village': village,
        'city': city,
        'thana': thana,
        'ward': ward,
        'area': area,
        'road': road,
        'house': house,
        'details': details,
      };

  /// Reads a saved area. Returns null if there is nothing in it. A text saved by an
  /// earlier version as a small object with an `en` name is also understood.
  static AreaLocation? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }

    String text(String key) {
      final value = json[key];
      if (value is String) {
        return value;
      }
      if (value is Map && value['en'] is String) {
        return value['en'] as String;
      }
      return '';
    }

    final district = Districts.byCode(json['district'] as String?);
    final area = AreaLocation(
      division: district?.division ?? Division.fromCode(json['division'] as String?),
      district: district,
      kind: AreaKind.fromCode(json['kind'] as String?),
      upazila: text('upazila'),
      union: text('union'),
      village: text('village'),
      city: text('city'),
      thana: text('thana'),
      ward: text('ward'),
      area: text('area'),
      road: text('road'),
      house: text('house'),
      details: text('details'),
    );
    return area.isEmpty ? null : area;
  }

  @override
  bool operator ==(Object other) =>
      other is AreaLocation &&
      other.division == division &&
      other.district == district &&
      other.kind == kind &&
      other.upazila == upazila &&
      other.union == union &&
      other.village == village &&
      other.city == city &&
      other.thana == thana &&
      other.ward == ward &&
      other.area == area &&
      other.road == road &&
      other.house == house &&
      other.details == details;

  @override
  int get hashCode => Object.hashAll(<Object?>[
        division,
        district,
        kind,
        upazila,
        union,
        village,
        city,
        thana,
        ward,
        area,
        road,
        house,
        details,
      ]);
}
