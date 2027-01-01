import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../l10n/l10n_ext.dart';
import '../../../utils/url_launcher_helper.dart';
import 'base_info_widget.dart';

class Others extends StatelessWidget {
  const Others({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        BaseInfoWidget(
          title: l10n.aboutOthersSectionTitle,
          children: [
            ListTile(
              title: Text(l10n.aboutChangelogTitle),
              subtitle: Text(l10n.aboutChangelogSubtitle),
              leading: const CircleAvatar(child: Icon(Icons.sticky_note_2)),
              onTap: () => context.safeLaunchURL(
                "https://github.com/SirusCodes/Heartry/blob/main/CHANGELOG.md",
                name: l10n.aboutChangelogLinkName,
              ),
            ),
            ListTile(
              title: Text(l10n.aboutPrivacyStatementTitle),
              subtitle: Text(l10n.aboutPrivacyStatementSubtitle),
              leading: const CircleAvatar(child: Icon(Icons.book)),
              onTap: () {
                context.safeLaunchURL(
                  "https://heartry.darshanrander.com/policy",
                  name: l10n.aboutPrivacyStatementLinkName,
                );
              },
            ),
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) => ListTile(
                title: Text(l10n.aboutVersionTitle),
                subtitle: snapshot.connectionState == ConnectionState.done && snapshot.hasData
                    ? Text(snapshot.data!.version)
                    : Text(l10n.aboutVersionUnavailable),
                leading: const CircleAvatar(child: Icon(Icons.info)),
                onTap: () {},
              ),
            ),
          ],
        ),
        Text(l10n.aboutMadeWithLove, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
        const SizedBox(height: 10),
      ],
    );
  }
}
