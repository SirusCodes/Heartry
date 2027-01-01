import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const localePrefKey = 'locale';

final localeProvider = AsyncNotifierProvider<LocaleNotifier, Locale?>(() => LocaleNotifier());

class LocaleNotifier extends AsyncNotifier<Locale?> {
  late SharedPreferences _sharedPreferences;

  Locale? _parseLocale(String? tag) {
    if (tag == null || tag.isEmpty) return null;
    final parts = tag.split(RegExp('[-_]'));
    if (parts.length >= 2) return Locale(parts[0], parts[1]);
    return Locale(parts[0]);
  }

  Future<void> setLocale(Locale? locale) async {
    if (locale == null) {
      await _sharedPreferences.remove(localePrefKey);
    } else {
      await _sharedPreferences.setString(localePrefKey, locale.toLanguageTag());
    }
    state = AsyncData(locale);
  }

  @override
  FutureOr<Locale?> build() async {
    _sharedPreferences = await SharedPreferences.getInstance();
    return _parseLocale(_sharedPreferences.getString(localePrefKey));
  }
}
