import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../data/account_api.dart';
import '../domain/purchase_service.dart';
import 'account_messages.dart';
import 'sign_in_form.dart';

/// Opens the lifetime unlock.
Future<void> openLifetimeUnlock(BuildContext context) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const UnlockScreen()),
    );

enum _Stage { idle, starting, waiting, done, failed }

/// One payment opens every paper, for good (Decision 046).
///
/// Access appears here only after the server confirms it: the screen reads the
/// order status the server took from the payment provider, then the account's
/// entitlements. Nothing on the phone marks a payment as made.
class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key, this.pollInterval = const Duration(seconds: 5)});

  final Duration pollInterval;

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  _Stage _stage = _Stage.idle;
  String? _orderId;
  String? _checkoutNote;
  String? _error;
  Timer? _poll;
  int _polls = 0;

  static const int _maxPolls = 24;

  @override
  void initState() {
    super.initState();
    unawaited(_resumePending());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _resumePending() async {
    final id = await ref.read(purchaseServiceProvider).pendingOrderId();
    if (id == null || !mounted) return;
    setState(() {
      _orderId = id;
      _stage = _Stage.waiting;
    });
    _startPolling();
  }

  Future<void> _buy() async {
    setState(() {
      _stage = _Stage.starting;
      _error = null;
    });
    try {
      final order = await ref.read(purchaseServiceProvider).start();
      if (!mounted) return;
      setState(() {
        _orderId = order.orderId;
        _stage = _Stage.waiting;
        _checkoutNote = switch (order.checkoutKind) {
          'mock' => 'Test mode: no money is taken. The order completes only '
              'when the developer sends a signed test payment.',
          // Opening a provider's page is added with the provider.
          _ => 'This version of the app cannot open the payment page yet.',
        };
      });
      _startPolling();
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.alreadyOwned) {
        await _refreshAccess();
        return;
      }
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _error = accountErrorText(e);
        });
      }
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _polls = 0;
    _poll = Timer.periodic(widget.pollInterval, (_) => _check());
  }

  Future<void> _check() async {
    final id = _orderId;
    if (id == null) return;
    if (++_polls > _maxPolls) _poll?.cancel();
    try {
      final stage = await ref.read(purchaseServiceProvider).check(id);
      if (!mounted) return;
      switch (stage) {
        case PurchaseStage.completed:
          _poll?.cancel();
          _bumpAccess();
          setState(() => _stage = _Stage.done);
        case PurchaseStage.failed:
        case PurchaseStage.refunded:
        case PurchaseStage.revoked:
          _poll?.cancel();
          setState(() {
            _stage = _Stage.failed;
            _orderId = null;
            _error = 'The payment did not go through. Nothing was unlocked. '
                'You can try again.';
          });
        case PurchaseStage.pending:
        case PurchaseStage.unknown:
          break;
      }
    } on AccountApiException catch (e) {
      // Offline or briefly unavailable: keep the order and try again later.
      if (mounted && e.kind == AccountErrorKind.sessionExpired) {
        _poll?.cancel();
        setState(() => _error = accountErrorText(e));
      }
    }
  }

  Future<void> _refreshAccess() async {
    try {
      await ref.read(accountRepositoryProvider).syncEntitlements();
    } on AccountApiException catch (e) {
      if (mounted) setState(() => _error = accountErrorText(e));
    }
    _bumpAccess();
    if (mounted) setState(() => _stage = _Stage.idle);
  }

  void _bumpAccess() {
    ref.read(accountRevisionProvider.notifier).state++;
    ref.read(studyRevisionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountSummaryProvider).valueOrNull;
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? false;
    final offer = ref.watch(productOfferProvider);

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Unlock every paper', style: AppTypography.typeHeading3),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            if (hasAccess || _stage == _Stage.done)
              const _Unlocked()
            else ...[
              const _Explanation(),
              const SizedBox(height: AppSpacing.spaceLg),
              _price(offer),
              const SizedBox(height: AppSpacing.spaceLg),
              if (account == null || account.needsSignIn) ...[
                Text(
                  account == null
                      ? 'Sign in with your email first. The unlock belongs to '
                          'your account, so you can restore it on a new phone. '
                          'Already paid? Sign in and it comes back.'
                      : 'Your sign-in has expired. Sign in again.',
                  style: AppTypography.typeBody,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                SignInForm(onSignedIn: () => setState(() {})),
              ] else
                _purchase(offer.valueOrNull, account.email),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                Text(
                  _error!,
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorError),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _price(AsyncValue<ProductOffer> offer) {
    final text = offer.when(
      data: (o) => priceText(o.priceMinor, o.currency) ?? 'Price not set yet',
      loading: () => 'Loading price…',
      error: (_, __) => 'Price unavailable offline',
    );
    return Text(text, style: AppTypography.typeHeading2);
  }

  Widget _purchase(ProductOffer? offer, String? email) {
    final available = offer?.available ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (email != null)
          Text('Signed in as $email', style: AppTypography.typeCaption),
        const SizedBox(height: AppSpacing.spaceMs),
        switch (_stage) {
          _Stage.waiting => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LinearProgressIndicator(),
                const SizedBox(height: AppSpacing.spaceMs),
                const Text(
                  'Waiting for the payment to be confirmed. You can leave this '
                  'screen; papers unlock as soon as it is confirmed.',
                  style: AppTypography.typeBody,
                ),
                if (_checkoutNote != null) ...[
                  const SizedBox(height: AppSpacing.spaceSm),
                  Text(_checkoutNote!, style: AppTypography.typeCaption),
                ],
                const SizedBox(height: AppSpacing.spaceMs),
                AppButton(
                  label: 'Check payment status',
                  variant: AppButtonVariant.secondary,
                  onPressed: _check,
                ),
              ],
            ),
          _ => AppButton(
              label: _stage == _Stage.starting
                  ? 'Starting…'
                  : available
                      ? 'Pay once and unlock'
                      : 'Buying is not open yet',
              onPressed:
                  available && _stage != _Stage.starting ? _buy : null,
              isFullWidth: true,
            ),
        },
        if (offer?.testMode ?? false) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          const Text(
            'Test build: payments here are simulated.',
            style: AppTypography.typeCaption,
          ),
        ],
        const SizedBox(height: AppSpacing.spaceSm),
        AppButton(
          label: 'I already paid: check my access',
          variant: AppButtonVariant.text,
          onPressed: _refreshAccess,
        ),
      ],
    );
  }
}

class _Explanation extends StatelessWidget {
  const _Explanation();

  @override
  Widget build(BuildContext context) {
    const points = [
      'Pay once. There is no subscription and nothing to renew.',
      'Every paper in the app opens, including papers added later.',
      'Lasts for as long as EUEE Prep is offered.',
      'Downloaded papers keep working without internet.',
      'Sign in on a new phone to get it back.',
      'Free papers stay free, with no account.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in points)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_rounded,
                    size: 20, color: AppColors.colorSuccess),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(child: Text(p, style: AppTypography.typeBody)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Unlocked extends StatelessWidget {
  const _Unlocked();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.lock_open_rounded,
            size: 48, color: AppColors.colorSuccess),
        const SizedBox(height: AppSpacing.spaceMd),
        const Text(
          'Every paper is unlocked',
          style: AppTypography.typeHeading2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        const Text(
          'Download any paper from its subject. Downloaded papers work '
          'without internet.',
          style: AppTypography.typeBody,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        AppButton(
          label: 'Back to papers',
          onPressed: () => Navigator.of(context).maybePop(),
          isFullWidth: true,
        ),
      ],
    );
  }
}
