/// Ethiopian mobile numbers, the same rule as the server's normalisePhone
/// (content-studio/lib/student-account.ts): 09…, 07…, 2519…, +2519… or 9…,
/// with spaces or dashes, become +2519XXXXXXXX. Anything else is null.
///
/// The number is collected for the record only. Nothing is sent to it.
String? normalisePhone(String raw) {
  final compact = raw.replaceAll(RegExp(r'[\s-]'), '');
  final m = RegExp(r'^(?:\+?251|0)?([79]\d{8})$').firstMatch(compact);
  return m == null ? null : '+251${m.group(1)}';
}
