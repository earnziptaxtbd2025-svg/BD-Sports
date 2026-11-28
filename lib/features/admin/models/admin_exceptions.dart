/// Errors raised by the admin layer. [statusCode] mirrors the HTTP code a real
/// backend would return, [messageKey] is an AdminStrings key for the UI.
class AdminException implements Exception {
  const AdminException(this.statusCode, this.messageKey, [this.detail]);
  final int statusCode;
  final String messageKey;
  final String? detail;
  @override
  String toString() => 'AdminException($statusCode, $messageKey, $detail)';
}

class UnauthorizedException extends AdminException {
  const UnauthorizedException() : super(401, 'err_unauthorized');
}

class ForbiddenException extends AdminException {
  const ForbiddenException() : super(403, 'err_forbidden');
}

class NotFoundException extends AdminException {
  const NotFoundException(String key) : super(404, key);
}

class InvalidTransitionException extends AdminException {
  const InvalidTransitionException() : super(409, 'err_invalid_transition');
}

class AlreadyDoneException extends AdminException {
  const AlreadyDoneException(String key) : super(409, key);
}

class ConcurrentActionException extends AdminException {
  const ConcurrentActionException() : super(409, 'err_concurrent');
}

class ValidationException extends AdminException {
  const ValidationException(String key, [String? detail]) : super(422, key, detail);
}

class NetworkAdminException extends AdminException {
  const NetworkAdminException() : super(0, 'err_network');
}

class ServerAdminException extends AdminException {
  const ServerAdminException() : super(500, 'err_server');
}
