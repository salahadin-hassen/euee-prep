import 'package:euee_prep/features/account/presentation/account_messages.dart';
import 'package:euee_prep/features/entitlements/domain/services/paper_access_policy.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PaperAccess from the catalog', () {
    test('no field means the server does not tier papers: open', () {
      expect(PaperAccess.fromCatalog(null), PaperAccess.open);
    });
    test('known values', () {
      expect(PaperAccess.fromCatalog('trial'), PaperAccess.trial);
      expect(PaperAccess.fromCatalog('paid'), PaperAccess.paid);
    });
    test('an unknown value is treated as paid (fails closed)', () {
      expect(PaperAccess.fromCatalog('premium'), PaperAccess.paid);
    });
  });

  test('every tier reads back from the phone as it was written', () {
    for (final access in PaperAccess.values) {
      expect(PaperAccess.fromWire(access.wire), access);
    }
    expect(PaperAccess.fromWire(null), PaperAccess.open);
    expect(PaperAccess.fromWire('premium'), PaperAccess.paid);
  });

  group('PaperAccessPolicy', () {
    test('free and open papers download and open without an account', () {
      for (final a in [PaperAccess.open, PaperAccess.trial]) {
        expect(PaperAccessPolicy.canDownload(a, hasLifetimeAccess: false), isTrue);
        expect(PaperAccessPolicy.canOpen(a, hasLifetimeAccess: false), isTrue);
      }
    });
    test('paid papers need the unlock to download or open', () {
      expect(PaperAccessPolicy.canDownload(PaperAccess.paid, hasLifetimeAccess: false), isFalse);
      expect(PaperAccessPolicy.canOpen(PaperAccess.paid, hasLifetimeAccess: false), isFalse);
      expect(PaperAccessPolicy.canDownload(PaperAccess.paid, hasLifetimeAccess: true), isTrue);
      expect(PaperAccessPolicy.canOpen(PaperAccess.paid, hasLifetimeAccess: true), isTrue);
    });
    test('papers downloaded before tiers existed are never taken away', () {
      expect(PaperAccessPolicy.canOpen(null, hasLifetimeAccess: false), isTrue);
    });
  });

  test('price text never invents a price', () {
    expect(priceText(null, null), isNull);
    expect(priceText(1000, null), isNull);
    expect(priceText(123456, 'TST'), '1234.56 TST');
  });
}
