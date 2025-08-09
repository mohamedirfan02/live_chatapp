import 'dart:developer' as developer;

class AppLogger {
  static void log(String message, {String tag = 'APP_LOG'}) {
    developer.log(message, name: tag);
  }

  static void error(Object error, {StackTrace? stackTrace, String tag = 'APP_ERROR'}) {
    developer.log(
      'Error: $error',
      name: tag,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
