import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/app_text_field.dart';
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

/// One payment opens every paper, for good (Decision 047).
///
/// The student sends the money by Telebirr or CBE to the account the server
/// shows, then reports the transfer. An administrator checks it against the
/// real account statement. Papers unlock only when the server's entitlement
/// list says so: nothing on this screen, and nothing the student types,
/// unlocks anything.
class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key, this.now});

  /// Injected clock for tests.
  final DateTime Function()? now;

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  PurchaseOrder? _order;
  bool _busy = false;
  bool _resuming = true;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    unawaited(_resume());
  }

  PurchaseService get _purchases => ref.read(purchaseServiceProvider);

  Future<void> _resume() async {
    _error = null;
    try {
      final id = await _purchases.pendingOrderId();
      if (id != null) await _refresh(id);
    } finally {
      if (mounted) setState(() => _resuming = false);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
    } on AccountApiException catch (e) {
      if (e.kind == AccountErrorKind.alreadyOwned) {
        await _checkAccess();
      } else if (mounted) {
        setState(() => _error = accountErrorText(e));
      }
    } catch (e) {
      if (mounted) setState(() => _error = accountErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh(String id) async {
    try {
      final order = await _purchases.refresh(id);
      if (!mounted) return;
      setState(() => _order = order);
    } on AccountApiException catch (e) {
      // Offline: keep the order; the student can check again later.
      if (mounted) setState(() => _error = accountErrorText(e));
    }
  }

  Future<void> _start() => _run(() async {
        final order = await _purchases.start();
        if (mounted) setState(() => _order = order);
      });

  Future<void> _submit(PaymentReport report) => _run(() async {
        final order = await _purchases.submit(_order!.orderId, report);
        if (mounted) setState(() => _order = order);
      });

  /// Asks first: the button sits under "Send for checking", and a student who
  /// has already sent the money must not lose the order to a stray tap.
  Future<void> _confirmCancel() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'If you have already sent the money, keep the order and tap '
          '"Send for checking" instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel order'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep order'),
          ),
        ],
      ),
    );
    if (sure == true && mounted) await _cancel();
  }

  Future<void> _cancel() => _run(() async {
        await _purchases.cancel(_order!.orderId);
        if (mounted) {
          setState(() {
            _order = null;
            _notice = 'Order cancelled. Nothing was charged by the app.';
          });
        }
      });

  Future<void> _checkAccess() async {
    try {
      await ref.read(accountRepositoryProvider).syncEntitlements();
    } on AccountApiException catch (e) {
      if (mounted) setState(() => _error = accountErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountSummaryProvider).valueOrNull;
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? false;
    final offer = ref.watch(productOfferProvider);
    final order = _order;

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Unlock everything', style: AppTypography.typeHeading3),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            // Only the entitlement list unlocks: an "approved" order alone
            // shows nothing until the server's access has been read back.
            if (hasAccess)
              const _Unlocked()
            else if (account == null || account.needsSignIn) ...[
              const _Explanation(),
              const SizedBox(height: AppSpacing.spaceLg),
              ..._price(offer),
              Text(
                account == null
                    ? 'You need an account first. The unlock belongs to it and '
                        'works on one phone. Already paid? Sign in and it '
                        'comes back.'
                    : 'Your sign-in has expired. Sign in again.',
                style: AppTypography.typeBody,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              SignInForm(
                isNew: account == null,
                onSignedIn: () {
                  setState(() {});
                  unawaited(_resume());
                },
              ),
            ] else if (_resuming)
              const Center(child: CircularProgressIndicator())
            else if (order == null || order.isClosed)
              ..._startView(offer, account.phone, order)
            else if (order.stage == PurchaseStage.awaitingPayment)
              _PayAndReport(
                order: order,
                methods: offer.valueOrNull?.paymentMethods ?? const [],
                busy: _busy,
                now: widget.now ?? DateTime.now,
                onSubmit: _submit,
                onCancel: _confirmCancel,
              )
            else
              _Checking(
                order: order,
                busy: _busy,
                onRefresh: () => _run(() => _refresh(order.orderId)),
              ),
            if (_notice != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Text(_notice!, style: AppTypography.typeBody),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Text(
                _error!,
                key: const Key('unlock-error'),
                style:
                    AppTypography.typeBody.copyWith(color: AppColors.colorError),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _startView(
      AsyncValue<ProductOffer> offer, String? phone, PurchaseOrder? closed) {
    final available = offer.valueOrNull?.available ?? false;
    return [
      if (closed?.stage == PurchaseStage.rejected) ...[
        _Banner(
          tone: AppColors.colorErrorTint,
          title: 'Payment ${closed!.reference} was not approved',
          body: closed.rejectionReason ??
              'The transfer could not be matched. Check the details and try again.',
        ),
        const SizedBox(height: AppSpacing.spaceLg),
      ],
      if (closed?.stage == PurchaseStage.revoked) ...[
        const _Banner(
          tone: AppColors.colorErrorTint,
          title: 'This purchase was revoked',
          body: 'Contact support if you think this is a mistake.',
        ),
        const SizedBox(height: AppSpacing.spaceLg),
      ],
      const _Explanation(),
      const SizedBox(height: AppSpacing.spaceLg),
      ..._price(offer),
      if (phone != null) ...[
        Text('Signed in as $phone', style: AppTypography.typeCaption),
        const SizedBox(height: AppSpacing.spaceMs),
      ],
      // Without a price or an account to pay to, there is nothing to press.
      if (available) ...[
        AppButton(
          key: const Key('unlock-start'),
          label: _busy ? 'Preparing your order…' : 'Buy lifetime access',
          onPressed: _busy ? null : _start,
          isFullWidth: true,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
      ],
      AppButton(
        label: 'I already paid: check my access',
        variant: AppButtonVariant.text,
        onPressed: _busy ? null : () => _run(_checkAccess),
      ),
    ];
  }

  /// The price with the space under it, or nothing while there is none.
  List<Widget> _price(AsyncValue<ProductOffer> offer) {
    final text = offer.when(
      data: (o) => priceText(o.priceMinor, o.currency),
      loading: () => 'Loading price…',
      error: (_, __) => 'Price unavailable offline',
    );
    return [
      if (text != null) ...[
        Text(text, style: AppTypography.typeHeading2),
        const SizedBox(height: AppSpacing.spaceLg),
      ],
    ];
  }
}

/// Where to send the money, then the form to report it.
class _PayAndReport extends StatefulWidget {
  const _PayAndReport({
    required this.order,
    required this.methods,
    required this.busy,
    required this.now,
    required this.onSubmit,
    required this.onCancel,
  });

  final PurchaseOrder order;
  final List<PaymentMethod> methods;
  final bool busy;
  final DateTime Function() now;
  final void Function(PaymentReport) onSubmit;
  final VoidCallback onCancel;

  @override
  State<_PayAndReport> createState() => _PayAndReportState();
}

class _PayAndReportState extends State<_PayAndReport> {
  final _reference = TextEditingController();
  final _amount = TextEditingController();
  final _payer = TextEditingController();
  String? _method;
  late DateTime _paidAt = widget.now();
  String? _formError;

  @override
  void initState() {
    super.initState();
    if (widget.methods.length == 1) _method = widget.methods.single.id;
  }

  @override
  void dispose() {
    _reference.dispose();
    _amount.dispose();
    _payer.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final now = widget.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_paidAt));
    if (!mounted) return;
    setState(() {
      _paidAt = DateTime(date.year, date.month, date.day, time?.hour ?? 0,
          time?.minute ?? 0);
    });
  }

  void _send() {
    // A CBE receipt link has small and capital letters that matter.
    final cbe = _method == 'cbe';
    final typed = _reference.text.replaceAll(RegExp(r'\s'), '');
    final reference = cbe ? typed : typed.toUpperCase();
    final valid = RegExp(cbe
        ? r'^((https?://)?mbreciept\.cbe\.com\.et/)?[A-Za-z0-9-]{4,40}/?$'
        : r'^[A-Z0-9-]{4,40}$');
    final amount = parseMajorAmount(_amount.text);
    final error = _method == null
        ? 'Choose how you paid.'
        : !valid.hasMatch(reference)
            ? cbe
                ? 'Paste the receipt link from the CBE app or message.'
                : 'Enter the transaction reference from your receipt (letters and numbers).'
            : amount == null
                ? 'Enter the amount you sent.'
                : _paidAt.isAfter(widget.now().add(const Duration(minutes: 10)))
                    ? 'The time you paid cannot be in the future.'
                    : null;
    setState(() => _formError = error);
    if (error != null) return;
    widget.onSubmit(PaymentReport(
      method: _method!,
      transactionReference: reference,
      amountMinor: amount!,
      paidAt: _paidAt,
      payerName: _payer.text.trim().isEmpty ? null : _payer.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final price = priceText(o.amountMinor, o.currency)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Step 1: send the money', style: AppTypography.typeHeading3),
        const SizedBox(height: AppSpacing.spaceSm),
        Text('Send exactly $price to one of these accounts. Write your order '
            'reference in the reason or note of the transfer.',
            style: AppTypography.typeBody),
        const SizedBox(height: AppSpacing.spaceMs),
        _CopyRow(label: 'Order reference', value: o.reference, emphasise: true),
        _CopyRow(label: 'Amount', value: price),
        for (final m in widget.methods) ...[
          const SizedBox(height: AppSpacing.spaceMs),
          Text(m.displayName, style: AppTypography.typeButtonLabel),
          _CopyRow(label: 'Account name', value: m.accountName, copy: false),
          _CopyRow(label: 'Number', value: m.accountNumber),
          if (m.instructions != null && m.instructions!.trim().isNotEmpty)
            Text(m.instructions!, style: AppTypography.typeCaption),
        ],
        if (widget.methods.isEmpty)
          const Text(
            'Payment details are not available right now. Check your '
            'connection and open this screen again.',
            style: AppTypography.typeBody,
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        const _Banner(
          tone: AppColors.colorAccentTint,
          title: 'Keep your PIN to yourself',
          body: 'EUEE Prep will never ask for your Telebirr or bank PIN, '
              'password or a code sent to your phone. Nobody needs them to '
              'check your payment.',
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        const Text('Step 2: tell us you paid', style: AppTypography.typeHeading3),
        const SizedBox(height: AppSpacing.spaceSm),
        for (final m in widget.methods)
          RadioListTile<String>(
            key: Key('unlock-method-${m.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text('Paid with ${m.displayName}', style: AppTypography.typeBody),
            value: m.id,
            groupValue: _method,
            onChanged: (v) => setState(() => _method = v),
          ),
        const SizedBox(height: AppSpacing.spaceSm),
        AppTextField(
          key: const Key('unlock-reference'),
          controller: _reference,
          label: _method == 'cbe'
              ? 'Receipt link from CBE'
              : 'Transaction reference from the receipt',
          hintText: _method == 'cbe'
              ? 'Starts with mbreciept.cbe.com.et'
              : 'For example 8KJ2LM45QA',
          maxLength: 120,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        AppTextField(
          key: const Key('unlock-amount'),
          controller: _amount,
          label: 'Amount you sent (${o.currency})',
          hintText: price.split(' ').first,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Row(
          children: [
            Expanded(
              child: Text('Sent on ${_formatTime(_paidAt)}',
                  style: AppTypography.typeBody),
            ),
            AppButton(
              label: 'Change',
              variant: AppButtonVariant.text,
              onPressed: _pickTime,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        AppTextField(
          key: const Key('unlock-payer'),
          controller: _payer,
          label: 'Name the money was sent from (optional)',
          hintText: 'Only if it is not your own name',
          maxLength: 80,
        ),
        if (_formError != null) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          Text(_formError!,
              key: const Key('unlock-form-error'),
              style: AppTypography.typeBody.copyWith(color: AppColors.colorError)),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
        AppButton(
          key: const Key('unlock-submit'),
          label: widget.busy ? 'Sending…' : 'Send for checking',
          onPressed: widget.busy || widget.methods.isEmpty ? null : _send,
          isFullWidth: true,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        AppButton(
          label: 'Cancel this order',
          variant: AppButtonVariant.text,
          onPressed: widget.busy ? null : widget.onCancel,
        ),
      ],
    );
  }
}

/// Reported; waiting for an administrator.
class _Checking extends StatelessWidget {
  const _Checking({required this.order, required this.busy, required this.onRefresh});

  final PurchaseOrder order;
  final bool busy;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final declared = priceText(order.declaredAmountMinor, order.currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.hourglass_top_rounded,
            size: 40, color: AppColors.colorSecondary),
        const SizedBox(height: AppSpacing.spaceMd),
        const Text('We are checking your payment',
            style: AppTypography.typeHeading2, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.spaceSm),
        const Text(
          'Payments are checked by hand, usually within a day. You can close '
          'the app; papers unlock the next time it connects after approval.',
          style: AppTypography.typeBody,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        _CopyRow(label: 'Order reference', value: order.reference, copy: false),
        if (order.transactionReference != null)
          _CopyRow(label: 'Transaction', value: order.transactionReference!, copy: false),
        if (declared != null) _CopyRow(label: 'Amount sent', value: declared, copy: false),
        const SizedBox(height: AppSpacing.spaceLg),
        AppButton(
          key: const Key('unlock-refresh'),
          label: busy ? 'Checking…' : 'Check status',
          variant: AppButtonVariant.secondary,
          onPressed: busy ? null : onRefresh,
          isFullWidth: true,
        ),
      ],
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({
    required this.label,
    required this.value,
    this.copy = true,
    this.emphasise = false,
  });

  final String label;
  final String value;
  final bool copy;
  final bool emphasise;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label,
                style: AppTypography.typeCaption
                    .copyWith(color: AppColors.colorTextSecondary)),
          ),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              style: emphasise
                  ? AppTypography.typeHeading3
                  : AppTypography.typeBody,
            ),
          ),
          if (copy)
            IconButton(
              tooltip: 'Copy $label',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () {
                unawaited(Clipboard.setData(ClipboardData(text: value)));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$label copied')),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.tone, required this.title, required this.body});

  final Color tone;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      decoration: BoxDecoration(
        color: tone,
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.typeButtonLabel),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(body, style: AppTypography.typeBody),
        ],
      ),
    );
  }
}

String _formatTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

class _Explanation extends StatelessWidget {
  const _Explanation();

  @override
  Widget build(BuildContext context) {
    const points = [
      'Pay once. There is no subscription and nothing to renew.',
      'Every paper in the app opens, including papers added later.',
      'All notes, mind maps and flashcards open too, for every grade.',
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
          'Every paper and note is unlocked',
          style: AppTypography.typeHeading2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        const Text(
          'Download papers from their subject, and notes from More, Notes. '
          'Downloads work without internet.',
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
