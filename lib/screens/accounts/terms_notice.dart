import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../l10n.dart';

/// The terms and conditions, opened from the parent sign-in screen and from the
/// updated-terms screen. The text is in assets/i18n (terms.body).
Future<void> showTermsNotice(BuildContext context) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('terms.title')),
        content: SingleChildScrollView(child: Text(t('terms.body'), style: Fonts.body(14, height: 1.4))),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t('terms.close'))),
        ],
      ),
    );
