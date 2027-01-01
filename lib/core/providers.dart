import 'dart:io';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../features/account/data/account_api.dart';
import '../features/account/data/account_local_store.dart';
import '../features/account/domain/account_repository.dart';
import '../features/account/domain/purchase_service.dart';
import '../features/content/data/local_data_sources/content_pack_local_data_source.dart';
import '../features/content/data/local_data_sources/drift_import_transaction.dart';
import '../features/content/data/local_data_sources/exam_local_data_source.dart';
import '../features/content/data/local_data_sources/question_local_data_source.dart';
import '../features/content/data/repositories/content_pack_repository_impl.dart';
import '../features/content/data/repositories/exam_repository_impl.dart';
import '../features/content/data/repositories/question_repository_impl.dart';
import '../features/content/domain/models/exam.dart' as exam_model;
import '../features/content/domain/repositories/content_pack_repository.dart';
import '../features/content/domain/repositories/exam_repository.dart';
import '../features/content/domain/repositories/question_repository.dart';
import '../features/content/domain/services/content_import_service.dart';
import '../features/entitlements/data/local_data_sources/entitlement_local_data_source.dart';
import '../features/entitlements/data/local_data_sources/install_identity_local_data_source.dart';
import '../features/entitlements/data/repositories/entitlement_repository_impl.dart';
import '../features/entitlements/data/repositories/install_identity_repository_impl.dart';
import '../features/entitlements/domain/models/subject_access.dart';
import '../features/entitlements/domain/models/entitlement.dart'
    as entitlement_domain;
import '../features/entitlements/domain/repositories/entitlement_repository.dart';
import '../features/entitlements/domain/repositories/install_identity_repository.dart';
import '../features/exams/data/paper_list_provider.dart';
import '../features/exams/data/remote_data_sources/published_paper_remote_data_source.dart';
import '../features/exams/data/repositories/published_paper_repository_impl.dart';
import '../features/exams/domain/models/published_paper.dart';
import '../features/exams/domain/repositories/published_paper_repository.dart';
import '../features/exams/domain/services/paper_download_service.dart';
import '../features/exams/presentation/paper_download_controller.dart';
import '../features/progress/data/local_data_sources/attempt_local_data_source.dart';
import '../features/progress/data/repositories/attempt_repository_impl.dart';
import '../features/progress/data/question_links.dart';
import '../features/progress/data/study_store.dart';
import '../features/progress/domain/models/study_overview.dart';
import '../features/progress/domain/repositories/attempt_repository.dart';
import '../features/streams/data/local_data_sources/stream_local_data_source.dart';
import '../features/streams/data/repositories/stream_repository_impl.dart';
import '../features/streams/domain/models/stream_model.dart';
import '../features/streams/domain/repositories/stream_repository.dart';
import '../features/subjects/data/local_data_sources/subject_local_data_source.dart';
import '../features/subjects/data/repositories/subject_repository_impl.dart';
import '../features/subjects/domain/models/subject.dart' as domain;
import '../features/subjects/domain/repositories/subject_repository.dart';
import 'config/app_config.dart';
import 'database/app_database.dart';
import 'network/network_client.dart';
import 'security/content_protection.dart';
import 'security/key_wrapper.dart';
import 'utilities/device.dart';

/// Singleton AppDatabase — one instance for the app's lifetime.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

// ---------------------------------------------------------------------------
// Subjects
// ---------------------------------------------------------------------------

final subjectLocalDataSourceProvider = Provider<SubjectLocalDataSource>(
  (ref) => SubjectLocalDataSource(ref.watch(databaseProvider)),
);

final subjectRepositoryProvider = Provider<SubjectRepository>(
  (ref) => SubjectRepositoryImpl(ref.watch(subjectLocalDataSourceProvider)),
);

/// All subjects for a given stream, fetched from the repository.
///
/// Returns an empty list when no subjects exist for the stream (e.g. before
/// a content pack has been imported).
final subjectsByStreamProvider =
    FutureProvider.autoDispose.family<List<domain.Subject>, int>(
  (ref, streamId) async {
    final repo = ref.watch(subjectRepositoryProvider);
    return repo.getByStreamId(streamId);
  },
);

// ---------------------------------------------------------------------------
// Study progress
// ---------------------------------------------------------------------------

/// Bumped when answers are recorded, a paper is installed or a question is
/// saved. Everything derived from those rows watches it, so the tabs, which
/// stay mounted, never show old numbers.
final studyRevisionProvider = StateProvider<int>((ref) => 0);

final studyStoreProvider =
    Provider<StudyStore>((ref) => StudyStore(ref.watch(databaseProvider)));

/// Progress of one stream, derived from the Exam and Attempt tables on each
/// read (Decision 016).
final studyOverviewProvider =
    FutureProvider.autoDispose.family<StudyOverview, int>(
  (ref, streamId) async {
    ref.watch(studyRevisionProvider);
    final exams = await ref.watch(examRepositoryProvider).getAll();
    return StudyOverview.compute(
      subjects: await ref.watch(subjectsByStreamProvider(streamId).future),
      exams: exams,
      attempts: await ref.watch(attemptRepositoryProvider).getAll(),
      runStarts: await ref.watch(studyStoreProvider).runStarts(),
      aliases: await ref.watch(versionAliasesProvider.future),
      examResults: await ref.watch(studyStoreProvider).examResults(),
    );
  },
);

/// The timed exam still to be handed in, if there is one.
final examDraftProvider = FutureProvider<ExamDraft?>((ref) async {
  ref.watch(studyRevisionProvider);
  final draft = await ref.watch(studyStoreProvider).examDraft();
  if (draft == null) return null;
  return draft
      .inNewestVersion(await ref.watch(versionAliasesProvider.future));
});

/// How older installed versions of papers map onto the newest ones.
final versionAliasesProvider = FutureProvider<VersionAliases>((ref) async {
  ref.watch(studyRevisionProvider);
  final questions = ref.watch(questionRepositoryProvider);
  final exams = await ref.watch(examRepositoryProvider).getAll();
  final localIds = await questions.getPackLocalIds();
  final links = await readQuestionLinks(
    ref.watch(databaseProvider),
    questions,
    VersionAliases.from(exams, localIds).questions,
  );
  return VersionAliases.from(exams, localIds, links: links);
});

/// Saved questions, pointing at the newest installed version of each.
final savedQuestionIdsProvider = FutureProvider<List<int>>((ref) async {
  ref.watch(studyRevisionProvider);
  final aliases = await ref.watch(versionAliasesProvider.future);
  final saved = await ref.watch(studyStoreProvider).savedQuestionIds();
  return {for (final id in saved) aliases.question(id)}.toList();
});

// ---------------------------------------------------------------------------
// Streams
// ---------------------------------------------------------------------------

final streamLocalDataSourceProvider = Provider<StreamLocalDataSource>(
  (ref) => StreamLocalDataSource(ref.watch(databaseProvider)),
);

final streamRepositoryProvider = Provider<StreamRepository>(
  (ref) => StreamRepositoryImpl(ref.watch(streamLocalDataSourceProvider)),
);

/// The Preferred Stream id, read from the local settings table.
///
/// Returns `null` when the user has not yet completed onboarding. The
/// presentation layer handles this as a distinct state (prompt for stream
/// selection), not as an error.
final preferredStreamIdProvider = FutureProvider<int?>((ref) async {
  final db = ref.watch(databaseProvider);
  final value = await db.getSetting('preferred_stream_id');
  return value != null ? int.tryParse(value) : null;
});

/// All streams, loaded once. Screens derive display names from this
/// instead of kicking off a fresh repository future on every build.
final allStreamsProvider = FutureProvider<List<StreamModel>>((ref) {
  return ref.watch(streamRepositoryProvider).getAll();
});

// ---------------------------------------------------------------------------
// Install Identity
// ---------------------------------------------------------------------------

final installIdentityLocalDataSourceProvider =
    Provider<InstallIdentityLocalDataSource>(
  (ref) => InstallIdentityLocalDataSource(ref.watch(databaseProvider)),
);

final installIdentityRepositoryProvider = Provider<InstallIdentityRepository>(
  (ref) => InstallIdentityRepositoryImpl(
    ref.watch(installIdentityLocalDataSourceProvider),
  ),
);

/// Ensures the install identity exists, returning the install ID string.
///
/// This is the canonical source of the install ID for entitlement lookups.
final installIdProvider = FutureProvider<String>((ref) async {
  final repo = ref.watch(installIdentityRepositoryProvider);
  final identity = await repo.ensureCreated();
  return identity.installId;
});

/// Tells this phone from others for an unlocked account (Decision 064). The
/// install id stands in where Android gives none.
final deviceIdProvider = FutureProvider<String>(
  (ref) async =>
      await androidDeviceId() ?? await ref.watch(installIdProvider.future),
);

// ---------------------------------------------------------------------------
// Entitlements
// ---------------------------------------------------------------------------

final entitlementLocalDataSourceProvider = Provider<EntitlementLocalDataSource>(
  (ref) => EntitlementLocalDataSource(ref.watch(databaseProvider)),
);

final entitlementRepositoryProvider = Provider<EntitlementRepository>(
  (ref) => EntitlementRepositoryImpl(
    ref.watch(entitlementLocalDataSourceProvider),
  ),
);

/// Returns the active entitlement for a given stream, or `null` if none.
///
/// Depends on [installIdProvider] — if the install identity has not been
/// created yet this will emit an error (fail closed).
final activeEntitlementForStreamProvider = FutureProvider.autoDispose
    .family<entitlement_domain.Entitlement?, int>((ref, streamId) async {
  final installId = await ref.watch(installIdProvider.future);
  final repo = ref.watch(entitlementRepositoryProvider);
  return repo.getActiveByInstallIdAndStreamId(installId, streamId);
});

/// See [AppConfig.paymentsEnabled]; a provider so tests can cover both.
final paymentsEnabledProvider =
    Provider<bool>((ref) => AppConfig.paymentsEnabled);

/// Whether a stream's content is fully open on this install: always while
/// payments are off, otherwise only with an active entitlement. Screens ask
/// this rather than reading entitlements directly.
final streamAccessProvider =
    FutureProvider.autoDispose.family<bool, int>((ref, streamId) async {
  if (!ref.watch(paymentsEnabledProvider)) return true;
  return await ref.watch(activeEntitlementForStreamProvider(streamId).future) !=
      null;
});

/// Human-readable name for a stream slug.
String streamDisplayName(String slug) {
  switch (slug) {
    case 'natural_science':
      return 'Natural Science';
    case 'social_science':
      return 'Social Science';
    default:
      return slug;
  }
}

// ---------------------------------------------------------------------------
// Content (Exam, Question, ContentPack)
// ---------------------------------------------------------------------------

final contentPackLocalDataSourceProvider = Provider<ContentPackLocalDataSource>(
  (ref) => ContentPackLocalDataSource(ref.watch(databaseProvider)),
);

final contentPackRepositoryProvider = Provider<ContentPackRepository>(
  (ref) =>
      ContentPackRepositoryImpl(ref.watch(contentPackLocalDataSourceProvider)),
);

final examLocalDataSourceProvider = Provider<ExamLocalDataSource>(
  (ref) => ExamLocalDataSource(ref.watch(databaseProvider)),
);

final examRepositoryProvider = Provider<ExamRepository>(
  (ref) => ExamRepositoryImpl(ref.watch(examLocalDataSourceProvider)),
);

/// The device content key, wrapped by the Android Keystore (Decision 046).
final keyWrapperProvider =
    Provider<KeyWrapper>((ref) => const AndroidKeystoreWrapper());

final contentProtectionProvider = Provider<ContentProtection>(
  (ref) => ContentProtection(
    ref.watch(databaseProvider),
    ref.watch(keyWrapperProvider),
  ),
);

final questionLocalDataSourceProvider = Provider<QuestionLocalDataSource>(
  (ref) => QuestionLocalDataSource(
    ref.watch(databaseProvider),
    protection: ref.watch(contentProtectionProvider),
  ),
);

final questionRepositoryProvider = Provider<QuestionRepository>(
  (ref) => QuestionRepositoryImpl(ref.watch(questionLocalDataSourceProvider)),
);

/// Exams for a given subject, ordered by year.
final examsBySubjectProvider =
    FutureProvider.autoDispose.family<List<exam_model.Exam>, int>(
  (ref, subjectId) async {
    ref.watch(studyRevisionProvider);
    final repo = ref.watch(examRepositoryProvider);
    return latestVersions(await repo.getBySubjectId(subjectId));
  },
);

// ---------------------------------------------------------------------------
// Import
// ---------------------------------------------------------------------------

final contentImportServiceProvider = Provider<ContentImportService>((ref) {
  return ContentImportService(
    contentPackRepository: ref.watch(contentPackRepositoryProvider),
    streamRepository: ref.watch(streamRepositoryProvider),
    subjectRepository: ref.watch(subjectRepositoryProvider),
    questionRepository: ref.watch(questionRepositoryProvider),
    examRepository: ref.watch(examRepositoryProvider),
    transaction: DriftImportTransaction(ref.watch(databaseProvider)),
    currentAppVersion: AppConfig.currentAppVersion,
  );
});

// ---------------------------------------------------------------------------
// Published papers (catalog + download)
// ---------------------------------------------------------------------------

/// The app's single HTTP seam (`dart:io`-backed; see `core/network`).
final networkClientProvider = Provider<NetworkClient>(
  (ref) => IoNetworkClient(),
);

final publishedPaperRemoteDataSourceProvider =
    Provider<PublishedPaperRemoteDataSource>(
  (ref) => PublishedPaperRemoteDataSource(
    network: ref.watch(networkClientProvider),
    baseUrl: AppConfig.apiBaseUrl,
  ),
);

/// Catalog reads + installed-version lookups (reads only — importing stays
/// with `ContentImportService`).
final publishedPaperRepositoryProvider = Provider<PublishedPaperRepository>(
  (ref) => PublishedPaperRepositoryImpl(
    remote: ref.watch(publishedPaperRemoteDataSourceProvider),
    contentPackRepository: ref.watch(contentPackRepositoryProvider),
  ),
);

/// Where downloads are staged before validation (platform temp dir in the
/// app; overridable in tests).
final temporaryDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

/// Download pipeline: skip-if-installed → stream ZIP to temp → validate →
/// extract `content-pack.json` → existing import pipeline → cleanup.
final paperDownloadServiceProvider = Provider<PaperDownloadService>(
  (ref) => PaperDownloadService(
    repository: ref.watch(publishedPaperRepositoryProvider),
    contentPackRepository: ref.watch(contentPackRepositoryProvider),
    importService: ref.watch(contentImportServiceProvider),
    network: ref.watch(networkClientProvider),
    temporaryDirectory: ref.watch(temporaryDirectoryProvider),
    installId: () => ref.read(installIdProvider.future),
    accessToken: () => ref.read(accountRepositoryProvider).accessToken(),
    deviceId: () => ref.read(deviceIdProvider.future),
    recordAccess: (packId, access) => recordPackAccess(
      ref.read(databaseProvider),
      packId,
      access,
    ),
  ),
);

/// Remembers the tier a paper had when it was downloaded; sealing and the
/// open check both read it.
Future<void> recordPackAccess(
  AppDatabase db,
  String packId,
  PaperAccess access,
) =>
    db.into(db.packAccessTiers).insertOnConflictUpdate(
          PackAccessTiersCompanion.insert(
            packId: packId,
            tier: access.wire,
            recordedAt: DateTime.now().toUtc().toIso8601String(),
          ),
        );

/// When the server no longer calls a downloaded paper paid (it was made free,
/// or tiers were switched off), its record follows. Records are only ever
/// relaxed here, never tightened: a paper that opened keeps opening.
Future<bool> relaxPackTiers(AppDatabase db, List<PublishedPaper> papers) async {
  var changed = 0;
  for (final paper in papers) {
    if (paper.access == PaperAccess.paid) continue;
    changed += await (db.update(db.packAccessTiers)
          ..where((t) => t.packId.equals(paper.packId) & t.tier.equals('paid')))
        .write(PackAccessTiersCompanion(
      tier: Value(paper.access.wire),
      recordedAt: Value(DateTime.now().toUtc().toIso8601String()),
    ));
  }
  return changed > 0;
}

/// Tier of every downloaded paper, by pack id (`subject-year-stream`). Papers
/// downloaded before tiers existed have no entry and stay open.
final installedPaperAccessProvider =
    FutureProvider<Map<String, PaperAccess>>((ref) {
  ref.watch(studyRevisionProvider);
  return readInstalledPaperAccess(ref.watch(databaseProvider));
});

/// The same map, read from the database now: what the open-paper gate uses,
/// so it never acts on a stale value.
Future<Map<String, PaperAccess>> readInstalledPaperAccess(AppDatabase db) async {
  final rows = await db.select(db.packAccessTiers).get();
  return {for (final r in rows) r.packId: PaperAccess.fromWire(r.tier)};
}

/// Installed packs (`subject-year-stream#version`) whose questions this phone
/// cannot open: its key is gone, usually because the app's data was restored
/// onto another phone. They have to be downloaded again.
final unreadablePacksProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(studyRevisionProvider);
  // Without a key at all nothing can be said about any paper.
  if (await ref.watch(contentProtectionProvider).cipher() == null) return {};
  final questions = ref.watch(questionRepositoryProvider);
  final exams = latestVersions(await ref.watch(examRepositoryProvider).getAll());
  return {
    for (final exam in exams)
      if (!await questions.isPackReadable(exam.sourcePackId)) exam.sourcePackId,
  };
});

/// Published papers for a query, as the server lists them.
final publishedPapersProvider = FutureProvider.autoDispose
    .family<List<PublishedPaper>, PublishedPaperQuery>(
  (ref, query) => ref.watch(publishedPaperRepositoryProvider).fetchPapers(
        stream: query.stream,
        subjectSlug: query.subjectSlug,
        year: query.year,
      ),
);

/// Catalog entries for a query, each joined with its install status — the
/// list the Past Papers UI renders (Available / Installed / Update available).
/// The status is read again after an install; the server is not asked twice.
final papersWithStatusProvider = FutureProvider.autoDispose
    .family<List<PaperAvailability>, PublishedPaperQuery>(
  (ref, query) async {
    ref.watch(studyRevisionProvider);
    final papers = await ref.watch(publishedPapersProvider(query).future);
    await relaxPackTiers(ref.read(databaseProvider), papers);
    return ref
        .watch(publishedPaperRepositoryProvider)
        .withInstallStatus(papers);
  },
);

/// Papers on offer in a stream: every published one, or the app's own list
/// while the server can't be reached. Null while loading.
final _streamPapersProvider = Provider.autoDispose
    .family<List<PublishedPaper>?, int>((ref, streamId) {
  final slug = ref
      .watch(allStreamsProvider)
      .valueOrNull
      ?.where((s) => s.id == streamId)
      .firstOrNull
      ?.slug;
  if (slug == null) return null;
  final published =
      ref.watch(publishedPapersProvider(PublishedPaperQuery(stream: slug)));
  return published.valueOrNull ??
      (published.hasError
          ? ref
              .watch(paperListProvider)
              .valueOrNull
              ?.where((paper) => paper.stream == slug)
              .toList()
          : null);
});

/// How many papers are on offer, by subject slug. Null while loading.
final publishedPaperCountsProvider =
    Provider.autoDispose.family<Map<String, int>?, int>((ref, streamId) {
  final papers = ref.watch(_streamPapersProvider(streamId));
  if (papers == null) return null;
  final counts = <String, int>{};
  for (final paper in papers) {
    counts[paper.subjectSlug] = (counts[paper.subjectSlug] ?? 0) + 1;
  }
  return counts;
});

/// How much of each subject this student can use, by subject slug. Null while
/// it isn't known, when nothing should be called locked.
final subjectAccessProvider = Provider.autoDispose
    .family<Map<String, SubjectAccess>?, int>((ref, streamId) {
  final papers = ref.watch(_streamPapersProvider(streamId));
  final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull;
  final tiers = ref.watch(installedPaperAccessProvider).valueOrNull;
  final overview = ref.watch(studyOverviewProvider(streamId)).valueOrNull;
  if (papers == null ||
      hasAccess == null ||
      tiers == null ||
      overview == null) {
    return null;
  }
  return SubjectAccess.bySubject(
    papers,
    installed: [
      for (final paper in overview.papers)
        if (packIdOf(paper.exam.sourcePackId) case final id)
          (
            subjectSlug: paper.subject.slug,
            packId: id,
            tier: tiers[id],
          ),
    ],
    hasLifetimeAccess: hasAccess,
  );
});

/// Download lifecycle state (Downloading with progress / Installed / Failed).
final paperDownloadControllerProvider =
    NotifierProvider<PaperDownloadController, PaperDownloadState>(
  PaperDownloadController.new,
);

// ---------------------------------------------------------------------------
// Student account and the lifetime unlock (Decision 046)
// ---------------------------------------------------------------------------

final accountApiProvider = Provider<AccountApi>(
  (ref) => AccountApi(
    network: ref.watch(networkClientProvider),
    baseUrl: AppConfig.apiBaseUrl,
    deviceId: () => ref.read(deviceIdProvider.future),
  ),
);

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) {
    var isDisposed = false;
    ref.onDispose(() => isDisposed = true);
    return AccountRepository(
      api: ref.watch(accountApiProvider),
      store: AccountLocalStore(
        ref.watch(databaseProvider),
        protection: ref.watch(contentProtectionProvider),
      ),
      onChanged: () {
        if (!isDisposed) ref.read(accountRevisionProvider.notifier).state++;
      },
    );
  },
);

final purchaseServiceProvider = Provider<PurchaseService>(
  (ref) => PurchaseService(
    api: ref.watch(accountApiProvider),
    account: ref.watch(accountRepositoryProvider),
    db: ref.watch(databaseProvider),
  ),
);

/// Bumped by [AccountRepository] after every change to the stored account or
/// its access; screens never have to.
final accountRevisionProvider = StateProvider<int>((ref) => 0);

final accountSummaryProvider = FutureProvider<AccountSummary?>((ref) {
  ref.watch(accountRevisionProvider);
  return ref.watch(accountRepositoryProvider).current();
});

/// Whether the signed-in account has the lifetime unlock, from the cache of
/// the server's last answer: works offline. False when signed out.
final lifetimeAccessProvider = FutureProvider<bool>((ref) {
  ref.watch(accountRevisionProvider);
  return ref.watch(accountRepositoryProvider).hasLifetimeAccess();
});

/// The lifetime unlock as the server offers it (price may not be set yet).
final productOfferProvider = FutureProvider.autoDispose<ProductOffer>(
  (ref) => ref.watch(purchaseServiceProvider).offer(),
);

// ---------------------------------------------------------------------------
// Attempts
// ---------------------------------------------------------------------------

final attemptLocalDataSourceProvider = Provider<AttemptLocalDataSource>(
  (ref) => AttemptLocalDataSource(ref.watch(databaseProvider)),
);

final attemptRepositoryProvider = Provider<AttemptRepository>(
  (ref) => AttemptRepositoryImpl(ref.watch(attemptLocalDataSourceProvider)),
);
