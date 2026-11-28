/// Typed, API-safe error. [httpStatus] is the HTTP status the server maps it to.
class KnockoutError implements Exception {
  KnockoutError(this.code, this.message, [this.httpStatus = 400, this.details]);

  final String code;
  final String message;
  final int httpStatus;
  final Object? details;

  @override
  String toString() => 'KnockoutError($code): $message';
}

/// Factory for every error the knockout engine can raise.
abstract final class Err {
  static KnockoutError notFound(String what) => KnockoutError('NOT_FOUND', '$what was not found.', 404);
  static KnockoutError forbidden() => KnockoutError('FORBIDDEN', 'You are not authorized to manage this tournament.', 403);
  static KnockoutError unauthenticated() => KnockoutError('UNAUTHENTICATED', 'Sign in to continue.', 401);
  static KnockoutError badRequest(String msg, [Object? details]) => KnockoutError('BAD_REQUEST', msg, 400, details);
  static KnockoutError notKnockout(String msg, [Object? details]) => KnockoutError('NOT_KNOCKOUT', msg, 422, details);
  static KnockoutError notInitialized(String msg, [Object? details]) => KnockoutError('BRACKET_NOT_INITIALIZED', msg, 409, details);
  static KnockoutError unsupported(String msg, [Object? details]) => KnockoutError('UNSUPPORTED_BRACKET', msg, 422, details);
  static KnockoutError notEligible(String msg, [Object? details]) => KnockoutError('MATCH_NOT_ELIGIBLE', msg, 409, details);
  static KnockoutError invalidResult(String msg, [Object? details]) => KnockoutError('INVALID_RESULT', msg, 422, details);
  static KnockoutError slotConflict(String msg, [Object? details]) => KnockoutError('SLOT_CONFLICT', msg, 409, details);
  static KnockoutError championConflict(String msg, [Object? details]) => KnockoutError('CHAMPION_CONFLICT', msg, 409, details);
  static KnockoutError stale(String msg, [Object? details]) => KnockoutError('STALE_RESULT_VERSION', msg, 409, details);
  static KnockoutError conflictClosed(String msg, [Object? details]) => KnockoutError('CONFLICT_CLOSED', msg, 409, details);
}
