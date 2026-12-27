import 'package:flutter/material.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';

/// Short answers to what students ask most, readable offline.
class CommonQuestionsScreen extends StatelessWidget {
  const CommonQuestionsScreen({super.key});

  static const _questions = [
    (
      'What is free?',
      'Every paper, note and mind map without a lock on it. You can use them '
          'without an account.',
    ),
    (
      'How do I unlock every paper?',
      'Open anything with a lock and follow the steps. You need an account, '
          'then you pay once by Telebirr or CBE and send us the transaction '
          'number. When we have checked it, everything opens.',
    ),
    (
      'Can I study without internet?',
      'Yes. Once a paper is downloaded, it opens without internet. You need '
          'internet to download, to sign in and to unlock.',
    ),
    (
      'I forgot my password',
      'Message support. We check that the account is yours, then give you a '
          'new password.',
    ),
    (
      'I have a new phone',
      'If you have not paid, just sign in on the new phone. An account that '
          'has unlocked every paper works on one phone only, so message '
          'support and we move it for you.',
    ),
    (
      'It says my number already has an account',
      'Try signing in with that number. If you never made the account, '
          'message support and we free your number.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: Column(
        children: [
          const AppHeader(
            title: 'Common questions',
            leading: HeaderLeading.back,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: AppListCard(
                  rows: [for (final (q, a) in _questions) _Question(q, a)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.question, this.answer);

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        0,
        AppSpacing.spaceMd,
        AppSpacing.spaceMd,
      ),
      expandedAlignment: Alignment.centerLeft,
      iconColor: AppColors.colorPrimary,
      collapsedIconColor: AppColors.colorOutline,
      title: Text(
        question,
        style: AppTypography.typeBody.copyWith(fontWeight: FontWeight.w600),
      ),
      children: [Text(answer, style: AppTypography.typeBody)],
    );
  }
}
