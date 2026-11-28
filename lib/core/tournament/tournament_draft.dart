import 'dart:typed_data';

import '../location/area_location.dart';
import '../location/ground_location.dart';
import '../security/input_validators.dart';
import 'tournament.dart';
import 'tournament_enums.dart';
import 'tournament_validators.dart';

/// The answers typed so far in the Create Tournament form. It is plain data: the
/// screens read and change it, and [toTournament] turns it into a saved tournament.
class TournamentDraft {
  TournamentDraft();

  // Step 1: basic info.
  String name = '';
  TournamentSport sport = TournamentSport.football;
  String description = '';
  DateTime? startDate;
  DateTime? endDate;
  int maxTeams = 16;
  Uint8List? poster;

  // Step 2: rules and registration.
  TournamentFormat format = TournamentFormat.knockout;
  CricketFormat cricketFormat = CricketFormat.t20;
  int overs = 20;
  int matchMinutes = 40;
  int? minAge;
  int? maxAge;
  String rules = '';
  DateTime? registrationDeadline;
  TeamEntryMode entryMode = TeamEntryMode.fullSquad;
  int minPlayers = 7;
  int maxPlayers = 15;

  // Step 3: prizes and fee.
  int entryFee = 0;
  int? championPrize;
  int? runnerUpPrize;
  int? thirdPrize;
  Set<TournamentAward> awards = <TournamentAward>{};
  String prizeNote = '';
  Uint8List? prizePhoto;

  // Step 4: place and contact.
  AreaLocation? area;
  GroundLocation ground = const GroundLocation();
  Uint8List? groundPhoto;
  String organizerName = '';
  String organizationName = '';
  String contactPhone = '';

  bool get isCricket => sport == TournamentSport.cricket;

  /// true when the person has typed or chosen something worth asking about before
  /// leaving the form.
  bool get hasContent =>
      name.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      rules.trim().isNotEmpty ||
      startDate != null ||
      poster != null ||
      area != null;

  /// Changes the sport. Things that only make sense for one sport go back to the
  /// normal values of the new sport.
  void changeSport(TournamentSport value) {
    if (value == sport) {
      return;
    }
    sport = value;
    awards = <TournamentAward>{};
    if (isCricket) {
      minPlayers = 11;
      maxPlayers = 15;
      overs = cricketFormat.defaultOvers;
    } else {
      minPlayers = 7;
      maxPlayers = 15;
    }
  }

  /// Chooses T10, T20 or ODI and sets the usual number of overs for it.
  void changeCricketFormat(CricketFormat value) {
    cricketFormat = value;
    overs = value.defaultOvers;
  }

  /// Builds the tournament to save. Texts are cleaned, and values that belong to the
  /// other sport are left out.
  Tournament toTournament({
    required String id,
    required String organizerId,
    required TournamentStatus status,
    required DateTime createdAt,
  }) {
    final Set<TournamentPhotoKind> photos = <TournamentPhotoKind>{
      if (poster != null) TournamentPhotoKind.poster,
      if (groundPhoto != null) TournamentPhotoKind.ground,
      if (prizePhoto != null) TournamentPhotoKind.prize,
    };

    return Tournament(
      id: id,
      organizerId: organizerId,
      organizerName: InputValidators.sanitizeText(organizerName, maxLength: 60),
      organizationName: InputValidators.sanitizeText(
        organizationName,
        maxLength: TournamentValidators.maxOrganizationLength,
      ),
      contactPhone:
          InputValidators.normalizeBdPhone(contactPhone) ?? contactPhone.trim(),
      name: InputValidators.sanitizeText(name, maxLength: 80),
      sport: sport,
      description: InputValidators.sanitizeText(
        description,
        maxLength: TournamentValidators.maxDescriptionLength,
      ),
      status: status,
      startDate: startDate!,
      endDate: endDate!,
      registrationDeadline: registrationDeadline,
      maxTeams: maxTeams,
      format: format,
      cricketFormat: isCricket ? cricketFormat : null,
      overs: isCricket ? overs : null,
      matchMinutes: isCricket ? null : matchMinutes,
      minAge: minAge,
      maxAge: maxAge,
      rules: InputValidators.sanitizeText(
        rules,
        maxLength: TournamentValidators.maxRulesLength,
      ),
      entryMode: entryMode,
      minPlayers: minPlayers,
      maxPlayers: maxPlayers,
      entryFee: entryFee,
      championPrize: championPrize,
      runnerUpPrize: runnerUpPrize,
      thirdPrize: thirdPrize,
      awards: awards.intersection(TournamentAward.forSport(sport).toSet()),
      prizeNote: InputValidators.sanitizeText(prizeNote, maxLength: 200),
      area: area,
      ground: ground,
      photos: photos,
      createdAt: createdAt,
    );
  }
}
