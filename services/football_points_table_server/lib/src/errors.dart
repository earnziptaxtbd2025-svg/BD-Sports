/// Application error with a stable machine-readable code and an HTTP status.
/// Messages are safe to show to end users.
class AppError implements Exception {
  AppError(this.code, this.status, this.message, [this.details]);

  final String code;
  final int status;
  final String message;
  final Map<String, Object?>? details;

  @override
  String toString() => 'AppError($code, $status): $message';
}

abstract final class Errors {
  static AppError tournamentNotFound(int id) => AppError(
      'TOURNAMENT_NOT_FOUND', 404, 'Tournament not found.', {'tournamentId': id});

  static AppError matchNotFound(int id) =>
      AppError('MATCH_NOT_FOUND', 404, 'Match not found.', {'matchId': id});

  static AppError unauthenticated() =>
      AppError('UNAUTHENTICATED', 401, 'Please sign in to perform this action.');

  static AppError forbidden() => AppError('FORBIDDEN', 403,
      'You are not allowed to modify this tournament or its results.');

  static AppError validation(String message, [Map<String, Object?>? details]) =>
      AppError('VALIDATION_ERROR', 400, message, details);

  static AppError invalidResult(String message, [Map<String, Object?>? details]) =>
      AppError('INVALID_RESULT', 422, message, details);

  static AppError invalidMatch(String message, [Map<String, Object?>? details]) =>
      AppError('INVALID_MATCH', 409, message, details);

  static AppError unsupportedSport(Object? sport) => AppError(
      'UNSUPPORTED_SPORT',
      422,
      'This points table only supports football tournaments.',
      {'sport': sport});

  static AppError calculationFailed(Object cause) => AppError(
      'CALCULATION_FAILED',
      500,
      'Standings could not be calculated. Please try again.',
      {'cause': cause is ArgumentError ? '${cause.message}' : cause.toString()});

  static AppError databaseUnavailable() => AppError('DATABASE_UNAVAILABLE', 503,
      'The service is temporarily unavailable. Please try again shortly.');
}
