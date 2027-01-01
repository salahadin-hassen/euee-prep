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
    AccountErrorKind.wrongPassword =>
      'The phone number or password is not right.',
    AccountErrorKind.numberTaken =>
      'This number already has an account. Sign in, or message support if the '
          'account is not yours.',
    AccountErrorKind.otherPhone =>
      'This account is used on another phone. Message support to move it to '
          'this one.',
    AccountErrorKind.signInUnavailable =>
      error.message ?? 'Sign-in is not answering. Try again in a minute.',
    AccountErrorKind.noAccount ||
    AccountErrorKind.sessionExpired => 'Sign in again to continue.',
    AccountErrorKind.unavailable => 'The order could not be started. Try again later.',
    AccountErrorKind.alreadyOwned => 'This account already has every paper.',
    AccountErrorKind.conflict ||
    AccountErrorKind.notFound ||
    AccountErrorKind.keyAlreadyUsed =>
      error.message ?? 'That cannot be done for this order any more.',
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

/// "350" or "350.50" → 35000 / 35050 minor units; null when not a positive
/// amount. Same rule as the studio's parseMajorAmount.
int? parseMajorAmount(String raw) {
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$')
      .firstMatch(raw.replaceAll(RegExp(r'[\s,]'), ''));
  if (m == null) return null;
  final minor =
      int.parse(m.group(1)!) * 100 + int.parse((m.group(2) ?? '').padRight(2, '0'));
  return minor > 0 ? minor : null;
}
