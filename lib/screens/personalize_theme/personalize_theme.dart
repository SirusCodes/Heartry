import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n_ext.dart';
import '../../providers/theme_provider.dart';
import '../../utils/theme.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/color_picker_dialog.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../about_screen/widgets/base_info_widget.dart';

class PersonalizeScreen extends StatelessWidget {
  const PersonalizeScreen({super.key});

  static const String routePath = '/personalize';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: <Widget>[
              CScreenTitle(title: l10n.personalizeTitle),
              const _Body(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isIOS ? const OnlyBackButtonBottomAppBar() : null,
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final themeDetail = ref.watch(themeProvider);

    return themeDetail.when(
      data: (currentTheme) => BaseInfoWidget(
        title: l10n.personalizeThemeSectionTitle,
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.palette)),
            title: Text(l10n.personalizeThemeTitle),
            subtitle: Text(currentTheme.themeType.localizedLabel(l10n)),
            onTap: () async {
              final theme = ref.read(themeProvider.notifier);
              final selectedTheme = await _showThemeDialog(context, currentTheme.themeType);
              if (selectedTheme != null) theme.setTheme(selectedTheme);
            },
          ),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.format_color_fill_rounded)),
            title: Text(l10n.personalizeAccentColorTitle),
            onTap: () => showColorPickerWithDynamic(
              context: context,
              currentColor: currentTheme.accentColor,
              onOkPressed: (color, isDynamic) {
                final theme = ref.read(themeProvider.notifier);
                if (isDynamic)
                  theme.setToDynamicColor();
                else
                  theme.setAccentColor(color);
              },
            ),
          ),
        ],
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, st) => throw Exception("$err\n${"_" * 25}\nst"),
    );
  }

  Future<ThemeType?> _showThemeDialog(BuildContext context, ThemeType selected) {
    final l10n = context.l10n;
    return showDialog<ThemeType>(
      context: context,
      builder: (context) => RadioGroup<ThemeType>(
        groupValue: selected,
        onChanged: (theme) => _onThemeChanged(context, theme),
        child: SimpleDialog(
          title: Text(l10n.personalizeSelectThemeTitle),
          children: [
            RadioListTile<ThemeType>(title: Text(l10n.themeSystemDefault), value: ThemeType.system),
            RadioListTile<ThemeType>(title: Text(l10n.themeLight), value: ThemeType.light),
            RadioListTile<ThemeType>(title: Text(l10n.themeDark), value: ThemeType.dark),
            RadioListTile<ThemeType>(title: Text(l10n.themeBlack), value: ThemeType.black),
          ],
        ),
      ),
    );
  }

  void _onThemeChanged(BuildContext context, ThemeType? theme) {
    return Navigator.pop(context, theme);
  }
}
