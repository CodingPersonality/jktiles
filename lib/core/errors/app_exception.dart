/// Base exception type for controlled, user-safe failures across JK Trading Co.
sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class AuthException extends AppException {
  const AuthException(super.message, {super.cause});
}

class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause});
}

class UnexpectedException extends AppException {
  const UnexpectedException(super.message, {super.cause});
}
