import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/security/content_cipher.dart';
import 'package:euee_prep/core/security/content_protection.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/exams/support/fakes.dart';

Uint8List _key(int seed) =>
    Uint8List.fromList(List.generate(32, (i) => (i * 7 + seed) & 0xff));

void main() {
  group('ContentCipher', () {
    final cipher = ContentCipher(_key(1), random: Random(3));

    test('round-trips text, including non-ASCII and empty strings', () {
      for (final plain in ['What is 2 + 2?', 'ኢትዮጵያ ∫x dx', '']) {
        final sealed = cipher.seal(plain, 'question|p#1|q1|prompt');
        expect(ContentCipher.isSealed(sealed), isTrue);
        expect(sealed, isNot(contains(plain.isEmpty ? '\u0000' : plain)));
        expect(cipher.open(sealed, 'question|p#1|q1|prompt'), plain);
      }
    });

    test('the same text seals differently each time (random nonce)', () {
      final a = cipher.seal('same', 'c');
      final b = cipher.seal('same', 'c');
      expect(a, isNot(b));
    });

    test('a tampered byte is refused, not decrypted to garbage', () {
      final sealed = cipher.seal('answer is B', 'c');
      final chars = sealed.split('');
      final i = sealed.length - 5;
      chars[i] = chars[i] == 'A' ? 'B' : 'A';
      expect(() => cipher.open(chars.join(), 'c'),
          throwsA(isA<ContentSealException>()));
    });

    test('text moved to another question or field is refused', () {
      final sealed = cipher.seal('prompt text', 'question|p#1|q1|prompt');
      expect(() => cipher.open(sealed, 'question|p#1|q2|prompt'),
          throwsA(isA<ContentSealException>()));
      expect(() => cipher.open(sealed, 'question|p#1|q1|explanation'),
          throwsA(isA<ContentSealException>()));
    });

    test("another install's key cannot open it", () {
      final sealed = cipher.seal('prompt text', 'c');
      expect(() => ContentCipher(_key(2)).open(sealed, 'c'),
          throwsA(isA<ContentSealException>()));
    });

    test('plain text is not mistaken for sealed text', () {
      expect(ContentCipher.isSealed('A plain question'), isFalse);
      expect(ContentCipher.isSealed(null), isFalse);
      expect(() => cipher.open('A plain question', 'c'),
          throwsA(isA<ContentSealException>()));
    });
  });

  group('ContentProtection', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('makes one key per install, stores it only wrapped, and reuses it',
        () async {
      final wrapper = FakeKeyWrapper();
      final first = await ContentProtection(db, wrapper).cipher();
      final sealed = first!.seal('x', 'c');

      final rows = await db.select(db.deviceKeys).get();
      expect(rows, hasLength(1));
      expect(wrapper.wraps, 1);

      final again = await ContentProtection(db, wrapper).cipher();
      expect(again!.open(sealed, 'c'), 'x');
      expect(wrapper.wraps, 1, reason: 'the stored key is reused');
    });

    test('a key that will not unwrap (restored database) is replaced', () async {
      final wrapper = FakeKeyWrapper();
      final old = (await ContentProtection(db, wrapper).cipher())!;
      final sealed = old.seal('x', 'c');

      wrapper.lost = true;
      final protection = ContentProtection(db, wrapper);
      final fresh = await protection.cipher();
      expect(protection.keyReplaced, isTrue);
      expect(fresh, isNotNull);
      expect(() => fresh!.open(sealed, 'c'),
          throwsA(isA<ContentSealException>()));
    });

    test('no Keystore: no cipher, content stays as before', () async {
      final protection =
          ContentProtection(db, FakeKeyWrapper(available: false));
      expect(await protection.cipher(), isNull);
    });

    test('a busy Keystore never replaces the key, and is asked again',
        () async {
      final wrapper = FakeKeyWrapper();
      final sealed =
          (await ContentProtection(db, wrapper).cipher())!.seal('x', 'c');
      final before = (await db.select(db.deviceKeys).get()).single;

      ContentProtection protection() =>
          ContentProtection(db, wrapper, retryDelay: Duration.zero);

      wrapper.busyUnwraps = 1;
      expect((await protection().cipher())!.open(sealed, 'c'), 'x');

      // Busy for longer than one call waits: the next call still recovers.
      wrapper.busyUnwraps = 3;
      final later = protection();
      expect(await later.cipher(), isNull);
      expect(later.keyReplaced, isFalse);
      expect((await later.cipher())!.open(sealed, 'c'), 'x');
      expect((await db.select(db.deviceKeys).get()).single, before);
    });
  });
}
