import '../data/account_api.dart';

/// What to tell the student when an account call fails: what happened and
/// what to do next.
String accountErrorText(Object error) {
  if (error is! AccountApiException) {
    return 'Something went wrong. Try again.';
  }
  return switch (error.kind) {
    AccountErrorKind.network =>
      'No connection. Check your internet and try again.',
    AccountErrorKind.invalidInput =>
      error.message ?? 'Check what you entered and try again.',
    AccountErrorKind.tooManyAttempts =>
      'Too many attempts. Wait an hour, then try again.',
    AccountErrorKind.invalidCode =>
      'That code is not right or has expired. Request a new one.',
    AccountErrorKind.sessionExpired => 'Sign in again to continue.',
    AccountErrorKind.unavailable => 'Buying is not open yet.',
    AccountErrorKind.alreadyOwned => 'This account already has every paper.',
    AccountErrorKind.server => 'The server could not do that. Try again later.',
  };
}

/// "350.00 ETB" from minor units. Null while the price is not set.
String? priceText(int? minor, String? currency) {
  if (minor == null || currency == null) return null;
  final whole = minor ~/ 100;
  final cents = (minor % 100).toString().padLeft(2, '0');
  return '$whole.$cents $currency';
}
