import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/router.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_logo.dart';

/// « À propos » : version, équipe, attribution ARASAAC, confidentialité.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text('about.title'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogo(size: 56, withName: true),
                  const SizedBox(height: 8),
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snapshot) {
                      final info = snapshot.data;
                      final version = info == null
                          ? ''
                          : '${info.version} (${info.buildNumber})';
                      return Text('${'about.version'.tr()} : $version');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('about.team'.tr(), style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text('about.team_names'.tr()),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'about.arasaac_title'.tr(),
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('about.arasaac_text'.tr()),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              onTap: () => context.push(AppRoutes.privacy),
              child: Row(
                children: [
                  const Icon(Icons.privacy_tip_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: Text('about.privacy_button'.tr())),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
