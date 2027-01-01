import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../../l10n/l10n_ext.dart';
import '../../../utils/url_launcher_helper.dart';
import 'base_info_widget.dart';

const _profileURL = "https://darshanrander.com/darshan-min.jpg";

class Contributors extends StatefulWidget {
  const Contributors({super.key});

  @override
  State<Contributors> createState() => _ContributorsState();
}

class _ContributorsState extends State<Contributors> {
  bool _profileError = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BaseInfoWidget(
      title: l10n.aboutContributorsSectionTitle,
      children: <Widget>[
        InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () {
            context.safeLaunchURL(
              "https://darshanrander.com",
              name: "Darshan Rander",
              mode: LaunchMode.externalApplication,
            );
          },
          child: Padding(padding: const EdgeInsets.all(10), child: darshanInfo(context)),
        ),
      ],
    );
  }

  Column darshanInfo(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: <Widget>[
        CircleAvatar(
          minRadius: 50,
          maxRadius: 60,
          onBackgroundImageError: (exception, stackTrace) {
            if (exception is SocketException) {
              setState(() {
                _profileError = true;
              });
              return;
            }
            throw Exception(stackTrace);
          },
          backgroundImage: !_profileError ? const NetworkImage(_profileURL) : null,
          child: _profileError ? const Icon(Icons.person, size: 80) : null,
        ),
        const SizedBox(height: 10),
        Text("Darshan Rander", textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        Text(l10n.aboutRoleLeadDeveloper, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
