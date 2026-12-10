import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/error_view.dart';

/// Centralized error handling for Flutter widget errors and uncaught async errors.
class ErrorHandler {
  const ErrorHandler._();

  static void register() {
    FlutterError.onError = (FlutterErrorDetails details) {
      if (kDebugMode) {
        FlutterError.presentError(details);
      }
      logError(
        details.exception,
        stackTrace: details.stack,
        context: details.context?.toDescription(),
      );
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      logError(error, stackTrace: stack, context: 'PlatformDispatcher');
      return true;
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      return ErrorView(
        title: 'Something went wrong',
        message: kDebugMode
            ? details.exceptionAsString()
            : 'Please return to the home screen and try again.',
      );
    };
  }

  static void logError(
    Object error, {
    StackTrace? stackTrace,
    String? context,
  }) {
    developer.log(
      error.toString(),
      name: context ?? 'JKTradingCo.Error',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
