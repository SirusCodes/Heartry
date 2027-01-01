import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n_ext.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import 'widgets/contributors.dart';
import 'widgets/others.dart';
import 'widgets/support_development.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String routePath = '/about';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: <Widget>[
              CScreenTitle(title: l10n.aboutTitle),
              const Contributors(),
              const SupportDevelopment(),
              const Others(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isIOS ? const OnlyBackButtonBottomAppBar() : null,
    );
  }
}
