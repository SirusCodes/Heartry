import 'package:flutter_quill/flutter_quill.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const testLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
  FlutterQuillLocalizations.delegate,
];
