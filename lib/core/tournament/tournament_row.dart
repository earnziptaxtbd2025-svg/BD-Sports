import 'tournament.dart';
import 'tournament_dates.dart';

String _snake(String camel) => camel.replaceAllMapped(
      RegExp(r'[A-Z]'),
      (Match match) => '_${match[0]!.toLowerCase()}',
    );

/// The columns of the `tournaments` table for one tournament (see
/// supabase/migrations/0003_tournaments.sql). Words in enum values are joined with an
/// underscore in the database (`pending_approval`).
///
/// [organizerId] is always the signed-in account, never a value from the queued data.
Map<String, dynamic> tournamentRow(Tournament tournament, String organizerId) {
  return <String, dynamic>{
    'id': tournament.id,
    'organizer_id': organizerId,
    'name': tournament.name,
    'sport': tournament.sport.name,
    'description': tournament.description,
    'status': _snake(tournament.status.name),
    'start_date': TournamentDates.toText(tournament.startDate),
    'end_date': TournamentDates.toText(tournament.endDate),
    'registration_deadline': tournament.registrationDeadline == null
        ? null
        : TournamentDates.toText(tournament.registrationDeadline!),
    'max_teams': tournament.maxTeams,
    'format': _snake(tournament.format.name),
    'cricket_format': tournament.cricketFormat?.name,
    'overs': tournament.overs,
    'match_minutes': tournament.matchMinutes,
    'min_age': tournament.minAge,
    'max_age': tournament.maxAge,
    'rules': tournament.rules,
    'entry_mode': _snake(tournament.entryMode.name),
    'min_players': tournament.minPlayers,
    'max_players': tournament.maxPlayers,
    'entry_fee': tournament.entryFee,
    'champion_prize': tournament.championPrize,
    'runner_up_prize': tournament.runnerUpPrize,
    'third_prize': tournament.thirdPrize,
    'awards': tournament.awards.map((award) => _snake(award.name)).toList(),
    'prize_note': tournament.prizeNote,
    'division': tournament.area?.division?.name,
    'district_code': tournament.area?.district?.code,
    'area': tournament.area?.toJson(),
    'ground': tournament.ground.isEmpty ? null : tournament.ground.toJson(),
    'organizer_name': tournament.organizerName,
    'organization_name': tournament.organizationName,
    'contact_phone': tournament.contactPhone,
    'created_at': tournament.createdAt.toUtc().toIso8601String(),
  };
}
