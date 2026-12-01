import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// A short message along the bottom of the screen.
/// A short note at the bottom of the screen. [above] lifts it clear of
/// anything pinned to the bottom, like the home screen's bar.
void showMessage(BuildContext context, String message, {SnackBarAction? action, double above = 0}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        // Undo notes go away on their own too; otherwise they sit over the
        // screen until tapped.
        persist: false,
        duration: Duration(seconds: action == null ? 3 : 5),
        margin: above > 0 ? EdgeInsets.fromLTRB(16, 0, 16, above) : null,
      ),
    );
}

/// Records an unexpected error without crashing, and shows a calm message.
void reportError(
  BuildContext? context,
  Object error,
  StackTrace stack, {
  String message = "That didn't work. Try again.",
}) {
  if (!kDebugMode && !kIsWeb) {
    FirebaseCrashlytics.instance.recordError(error, stack);
  } else {
    debugPrint('$error\n$stack');
  }
  if (context != null && context.mounted) showMessage(context, message);
}

/// What a screen shows when its data couldn't load.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    this.message = "Couldn't load this. Check your connection.",
    this.onRetry,
    this.light = false,
  });

  final String message;
  final VoidCallback? onRetry;

  /// White text, for blue backgrounds.
  final bool light;

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : Theme.of(context).colorScheme.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: color),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontSize: 16),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: onRetry,
                child: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
