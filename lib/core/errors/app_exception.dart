/// An error with a message that is safe to show to the user.
class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Converts any error into a user-facing message without leaking details.
String friendlyError(Object error, [String fallback = 'Something went wrong. Please try again.']) =>
    error is AppException ? error.message : fallback;
