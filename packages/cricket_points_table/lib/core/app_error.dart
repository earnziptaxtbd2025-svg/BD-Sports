/// Port of src/errors.js. Same status codes / error codes as the Node version.
class AppError implements Exception {
  final int status;
  final String code;
  final String message;
  final Object? details;

  AppError(this.status, this.code, this.message, [this.details]);

  @override
  String toString() => message;
}
