import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/legal.dart';
import '../../theme/app_theme.dart';
import '../../l10n.dart';

/// The in-app privacy notice: what is stored, who can see it, and how to
/// delete it. Links to the full policy once [kPrivacyPolicyUrl] is set.
Future<void> showPrivacyNotice(BuildContext context) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('privacy.title')),
        content: SingleChildScrollView(child: Text(t('privacy.body'), style: Fonts.body(14, height: 1.4))),
        actions: [
          if (kPrivacyPolicyUrl.isNotEmpty)
            TextButton(
              onPressed: () => launchUrl(Uri.parse(kPrivacyPolicyUrl), mode: LaunchMode.externalApplication),
              child: Text(t('privacy.fullPolicy')),
            ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t('privacy.close'))),
        ],
      ),
    );
