import 'package:material_ui/material_ui.dart';

import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../about_screen/widgets/base_info_widget.dart';

class AccountSwitchDetailsArgs {
  const AccountSwitchDetailsArgs({required this.poemTitles, required this.templateTitles});

  final List<String> poemTitles;
  final List<String> templateTitles;
}

class AccountSwitchDetailsScreen extends StatelessWidget {
  const AccountSwitchDetailsScreen({super.key, required this.poemTitles, required this.templateTitles});

  static const String routePath = '/sync-account-switch-details';

  final List<String> poemTitles;
  final List<String> templateTitles;

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: [
              const CScreenTitle(title: 'Unsynced Items'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  'These poems and templates are not synced to the cloud and will be lost if you switch accounts. Nothing will be migrated.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (poemTitles.isNotEmpty)
                BaseInfoWidget(
                  title: 'POEMS (${poemTitles.length})',
                  children: [
                    for (final title in poemTitles)
                      ListTile(
                        leading: const Icon(Icons.article_outlined),
                        title: Text(title.trim().isEmpty ? 'Untitled poem' : title),
                      ),
                  ],
                ),
              if (poemTitles.isNotEmpty && templateTitles.isNotEmpty) const SizedBox(height: 8),
              if (templateTitles.isNotEmpty)
                BaseInfoWidget(
                  title: 'TEMPLATES (${templateTitles.length})',
                  children: [
                    for (final title in templateTitles)
                      ListTile(
                        leading: const Icon(Icons.style_outlined),
                        title: Text(title.trim().isEmpty ? 'Untitled template' : title),
                      ),
                  ],
                ),
              if (poemTitles.isEmpty && templateTitles.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('All poems and templates are synced.')),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isIOS ? const OnlyBackButtonBottomAppBar() : null,
    );
  }
}
