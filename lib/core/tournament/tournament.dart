import '../location/area_location.dart';
import '../location/ground_location.dart';
import 'tournament_dates.dart';
import 'tournament_enums.dart';

/// A tournament as it is saved on the phone (and later on the server).
///
/// Pictures are not inside: [photos] only says which ones exist. They are kept apart
/// (see `TournamentRepository.photo`) so lists load fast.
class Tournament {
  const Tournament({
    required this.id,
    required this.organizerId,
    required this.organizerName,
    required this.contactPhone,
    required this.name,
    required this.sport,
    required this.startDate,
    required this.endDate,
    required this.maxTeams,
    required this.format,
    required this.entryMode,
    required this.minPlayers,
    required this.maxPlayers,
    required this.entryFee,
    required this.createdAt,
    this.status = TournamentStatus.pendingApproval,
    this.organizationName = '',
    this.description = '',
    this.registrationDeadline,
    this.cricketFormat,
    this.overs,
    this.matchMinutes,
    this.minAge,
    this.maxAge,
    this.rules = '',
    this.championPrize,
    this.runnerUpPrize,
    this.thirdPrize,
    this.awards = const <TournamentAward>{},
    this.prizeNote = '',
    this.area,
    this.ground = const GroundLocation(),
    this.photos = const <TournamentPhotoKind>{},
  });

  /// Short public id (see `ShortId`), the same in the share link.
  final String id;
  final String organizerId;
  final String organizerName;
  final String organizationName;

  /// Mobile number as +8801XXXXXXXXX.
  final String contactPhone;

  final String name;
  final TournamentSport sport;
  final String description;
  final TournamentStatus status;

  // Dates (whole days, see TournamentDates).
  final DateTime startDate;
  final DateTime endDate;
  final DateTime? registrationDeadline;

  // Rules.
  final int maxTeams;
  final TournamentFormat format;

  /// Cricket only.
  final CricketFormat? cricketFormat;
  final int? overs;

  /// Football only: minutes of one match.
  final int? matchMinutes;
  final int? minAge;
  final int? maxAge;
  final String rules;

  // What a team gives when it registers.
  final TeamEntryMode entryMode;
  final int minPlayers;
  final int maxPlayers;

  // Money, in taka. A fee of 0 means free. A missing prize means none.
  final int entryFee;
  final int? championPrize;
  final int? runnerUpPrize;
  final int? thirdPrize;
  final Set<TournamentAward> awards;
  final String prizeNote;

  // Place.
  final AreaLocation? area;
  final GroundLocation ground;

  final Set<TournamentPhotoKind> photos;
  final DateTime createdAt;

  bool get isFree => entryFee == 0;

  bool get isCricket => sport == TournamentSport.cricket;

  /// The total of the cash prizes.
  int get prizeTotal =>
      (championPrize ?? 0) + (runnerUpPrize ?? 0) + (thirdPrize ?? 0);

  Tournament copyWith({
    TournamentStatus? status,
    Set<TournamentPhotoKind>? photos,
  }) {
    return Tournament(
      id: id,
      organizerId: organizerId,
      organizerName: organizerName,
      contactPhone: contactPhone,
      name: name,
      sport: sport,
      startDate: startDate,
      endDate: endDate,
      maxTeams: maxTeams,
      format: format,
      entryMode: entryMode,
      minPlayers: minPlayers,
      maxPlayers: maxPlayers,
      entryFee: entryFee,
      createdAt: createdAt,
      status: status ?? this.status,
      organizationName: organizationName,
      description: description,
      registrationDeadline: registrationDeadline,
      cricketFormat: cricketFormat,
      overs: overs,
      matchMinutes: matchMinutes,
      minAge: minAge,
      maxAge: maxAge,
      rules: rules,
      championPrize: championPrize,
      runnerUpPrize: runnerUpPrize,
      thirdPrize: thirdPrize,
      awards: awards,
      prizeNote: prizeNote,
      area: area,
      ground: ground,
      photos: photos ?? this.photos,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'organizerId': organizerId,
        'organizerName': organizerName,
        'organizationName': organizationName,
        'contactPhone': contactPhone,
        'name': name,
        'sport': sport.name,
        'description': description,
        'status': status.name,
        'startDate': TournamentDates.toText(startDate),
        'endDate': TournamentDates.toText(endDate),
        'registrationDeadline': registrationDeadline == null
            ? null
            : TournamentDates.toText(registrationDeadline!),
        'maxTeams': maxTeams,
        'format': format.name,
        'cricketFormat': cricketFormat?.name,
        'overs': overs,
        'matchMinutes': matchMinutes,
        'minAge': minAge,
        'maxAge': maxAge,
        'rules': rules,
        'entryMode': entryMode.name,
        'minPlayers': minPlayers,
        'maxPlayers': maxPlayers,
        'entryFee': entryFee,
        'championPrize': championPrize,
        'runnerUpPrize': runnerUpPrize,
        'thirdPrize': thirdPrize,
        'awards': awards.map((award) => award.name).toList(),
        'prizeNote': prizeNote,
        'area': area?.toJson(),
        'ground': ground.isEmpty ? null : ground.toJson(),
        'photos': photos.map((kind) => kind.name).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  /// Reads saved data. Returns null when something needed is missing or wrong.
  static Tournament? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }

    String text(String key) {
      final Object? value = json[key];
      return value is String ? value : '';
    }

    int? whole(String key) {
      final Object? value = json[key];
      return value is num ? value.toInt() : null;
    }

    final String id = text('id');
    final String name = text('name');
    final TournamentSport? sport = enumByName(TournamentSport.values, json['sport']);
    final DateTime? start = TournamentDates.fromText(json['startDate']);
    final DateTime? end = TournamentDates.fromText(json['endDate']);
    final TournamentFormat? format = enumByName(TournamentFormat.values, json['format']);
    final TeamEntryMode? entryMode = enumByName(TeamEntryMode.values, json['entryMode']);
    final int? maxTeams = whole('maxTeams');
    final int? minPlayers = whole('minPlayers');
    final int? maxPlayers = whole('maxPlayers');
    final int? entryFee = whole('entryFee');
    final DateTime? createdAt = DateTime.tryParse(text('createdAt'));

    if (id.isEmpty ||
        name.isEmpty ||
        sport == null ||
        start == null ||
        end == null ||
        format == null ||
        entryMode == null ||
        maxTeams == null ||
        minPlayers == null ||
        maxPlayers == null ||
        entryFee == null ||
        createdAt == null) {
      return null;
    }

    final Object? awardsJson = json['awards'];
    final Object? photosJson = json['photos'];

    return Tournament(
      id: id,
      organizerId: text('organizerId'),
      organizerName: text('organizerName'),
      organizationName: text('organizationName'),
      contactPhone: text('contactPhone'),
      name: name,
      sport: sport,
      description: text('description'),
      status: enumByName(TournamentStatus.values, json['status']) ??
          TournamentStatus.draft,
      startDate: start,
      endDate: end,
      registrationDeadline: TournamentDates.fromText(json['registrationDeadline']),
      maxTeams: maxTeams,
      format: format,
      cricketFormat: enumByName(CricketFormat.values, json['cricketFormat']),
      overs: whole('overs'),
      matchMinutes: whole('matchMinutes'),
      minAge: whole('minAge'),
      maxAge: whole('maxAge'),
      rules: text('rules'),
      entryMode: entryMode,
      minPlayers: minPlayers,
      maxPlayers: maxPlayers,
      entryFee: entryFee,
      championPrize: whole('championPrize'),
      runnerUpPrize: whole('runnerUpPrize'),
      thirdPrize: whole('thirdPrize'),
      awards: <TournamentAward>{
        if (awardsJson is List)
          for (final Object? item in awardsJson)
            if (enumByName(TournamentAward.values, item) != null)
              enumByName(TournamentAward.values, item)!,
      },
      prizeNote: text('prizeNote'),
      area: AreaLocation.fromJson(json['area']),
      ground: GroundLocation.fromJson(json['ground']) ?? const GroundLocation(),
      photos: <TournamentPhotoKind>{
        if (photosJson is List)
          for (final Object? item in photosJson)
            if (enumByName(TournamentPhotoKind.values, item) != null)
              enumByName(TournamentPhotoKind.values, item)!,
      },
      createdAt: createdAt.toUtc(),
    );
  }
}
