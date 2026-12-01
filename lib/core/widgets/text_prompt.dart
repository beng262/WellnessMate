import 'package:material_ui/material_ui.dart';

import '../theme/wm_palette.dart';

/// Asks for one line of text. Returns the trimmed text, or null if cancelled
/// or left empty.
///
/// The dialog owns its text controller, so it's only disposed once the
/// closing animation has finished.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String? message,
  String? label,
  String confirmLabel = 'Save',
  int? maxLength,
  TextInputType? keyboardType,
  TextCapitalization capitalization = TextCapitalization.sentences,
  Iterable<String>? autofillHints,
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (context) => _TextPromptDialog(
      title: title,
      initial: initial,
      message: message,
      label: label,
      confirmLabel: confirmLabel,
      maxLength: maxLength,
      keyboardType: keyboardType,
      capitalization: capitalization,
      autofillHints: autofillHints,
    ),
  );
  return (result == null || result.isEmpty) ? null : result;
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.message,
    required this.label,
    required this.confirmLabel,
    required this.maxLength,
    required this.keyboardType,
    required this.capitalization,
    required this.autofillHints,
  });

  final String title;
  final String initial;
  final String? message;
  final String? label;
  final String confirmLabel;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final Iterable<String>? autofillHints;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[
            Text(widget.message!),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: widget.maxLength,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.capitalization,
            autofillHints: widget.autofillHints,
            decoration: InputDecoration(
              labelText: widget.label,
              filled: true,
              fillColor: context.wm.foam,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
