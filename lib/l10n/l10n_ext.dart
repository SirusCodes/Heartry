import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/theme.dart';
import 'app_localizations.dart';

extension BuildContextL10n on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
  String get localeTag => Localizations.localeOf(this).toLanguageTag();

  DateFormat dateFormatYMMMd({bool includeTime = false}) =>
      includeTime ? DateFormat.yMMMd(localeTag).add_jm() : DateFormat.yMMMd(localeTag);

  DateFormat dateFormatYMMMEd({bool includeTime = false}) =>
      includeTime ? DateFormat.yMMMEd(localeTag).add_jm() : DateFormat.yMMMEd(localeTag);
}

extension ThemeTypeL10n on ThemeType {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ThemeType.system => l10n.themeSystemDefault,
    ThemeType.light => l10n.themeLight,
    ThemeType.dark => l10n.themeDark,
    ThemeType.black => l10n.themeBlack,
  };
}
