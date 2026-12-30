import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

enum AppLogLevel { verbose, debug, info, warning, error, fatal }

class AppLogger {
  const AppLogger._();

  static const instance = AppLogger._();

  void verbose(String message, {String name = 'Heartry'}) {
    log(AppLogLevel.verbose, message, name: name);
  }

  void debug(String message, {String name = 'Heartry'}) {
    log(AppLogLevel.debug, message, name: name);
  }

  void info(String message, {String name = 'Heartry'}) {
    log(AppLogLevel.info, message, name: name);
  }

  void warning(String message, {Object? error, StackTrace? stackTrace, String name = 'Heartry'}) {
    log(AppLogLevel.warning, message, name: name, error: error, stackTrace: stackTrace);
  }

  void error(String message, {Object? error, StackTrace? stackTrace, String name = 'Heartry'}) {
    log(AppLogLevel.error, message, name: name, error: error, stackTrace: stackTrace);
  }

  void fatal(String message, {Object? error, StackTrace? stackTrace, String name = 'Heartry'}) {
    log(AppLogLevel.fatal, message, name: name, error: error, stackTrace: stackTrace);
  }

  void log(AppLogLevel level, String message, {String name = 'Heartry', Object? error, StackTrace? stackTrace}) {
    if (!kReleaseMode) {
      developer.log(
        message,
        name: name,
        level: switch (level) {
          AppLogLevel.verbose => 500,
          AppLogLevel.debug => 700,
          AppLogLevel.info => 800,
          AppLogLevel.warning => 900,
          AppLogLevel.error => 1000,
          AppLogLevel.fatal => 1200,
        },
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }

    final formattedMessage = name == 'Heartry' ? message : '[$name] $message';
    if (error != null) {
      unawaited(
        Sentry.captureException(
          error,
          stackTrace: stackTrace ?? StackTrace.current,
          message: SentryMessage(formattedMessage),
          withScope: (scope) => scope.level = _sentryLevel(level),
        ),
      );
      return;
    }

    switch (level) {
      case AppLogLevel.verbose:
        Sentry.logger.trace(formattedMessage);
      case AppLogLevel.debug:
        Sentry.logger.debug(formattedMessage);
      case AppLogLevel.info:
        Sentry.logger.info(formattedMessage);
      case AppLogLevel.warning:
        Sentry.logger.warn(formattedMessage);
      case AppLogLevel.error:
        Sentry.logger.error(formattedMessage);
      case AppLogLevel.fatal:
        Sentry.logger.fatal(formattedMessage);
    }
  }

  SentryLevel _sentryLevel(AppLogLevel level) => switch (level) {
    AppLogLevel.verbose || AppLogLevel.debug => SentryLevel.debug,
    AppLogLevel.info => SentryLevel.info,
    AppLogLevel.warning => SentryLevel.warning,
    AppLogLevel.error => SentryLevel.error,
    AppLogLevel.fatal => SentryLevel.fatal,
  };
}
