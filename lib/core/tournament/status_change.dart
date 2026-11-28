import 'tournament_status.dart';

/// One line of the status history.
class StatusChange {
  const StatusChange({
    required this.id,
    required this.tournamentId,
    required this.from,
    required this.to,
    required this.at,
    this.byUserId,
    this.byName,
    this.reason,
  });

  /// Marker used as reason when the server refused a change.
  static const String serverRefusedReason = 'server_refused';

  final String id;
  final String tournamentId;
  final TournamentStatus from;
  final TournamentStatus to;
  final String? byUserId;
  final String? byName;
  final String? reason;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tournament_id': tournamentId,
        'from': from.code,
        'to': to.code,
        'by_user_id': byUserId,
        'by_name': byName,
        'reason': reason,
        'at': at.toUtc().toIso8601String(),
      };

  /// Returns null for damaged data.
  static StatusChange? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final tournamentId = json['tournament_id'];
    final fromCode = json['from'];
    final toCode = json['to'];
    final atText = json['at'];
    if (id is! String || id.isEmpty) return null;
    if (tournamentId is! String || tournamentId.isEmpty) return null;
    if (fromCode is! String || toCode is! String || atText is! String) {
      return null;
    }
    final from = TournamentStatus.tryFromCode(fromCode);
    final to = TournamentStatus.tryFromCode(toCode);
    final at = DateTime.tryParse(atText);
    if (from == null || to == null || at == null) return null;
    return StatusChange(
      id: id,
      tournamentId: tournamentId,
      from: from,
      to: to,
      byUserId: _optString(json['by_user_id']),
      byName: _optString(json['by_name']),
      reason: _optString(json['reason']),
      at: at.toUtc(),
    );
  }

  static String? _optString(Object? value) => value is String ? value : null;

  @override
  bool operator ==(Object other) =>
      other is StatusChange &&
      other.id == id &&
      other.tournamentId == tournamentId &&
      other.from == from &&
      other.to == to &&
      other.byUserId == byUserId &&
      other.byName == byName &&
      other.reason == reason &&
      other.at.isAtSameMomentAs(at);

  @override
  int get hashCode => Object.hash(
        id,
        tournamentId,
        from,
        to,
        byUserId,
        byName,
        reason,
        at.microsecondsSinceEpoch,
      );
}
