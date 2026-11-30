import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// A short message along the bottom of the screen.
void showMessage(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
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
  const ErrorView({super.key, this.message = "Couldn't load this. Check your connection.", this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}
