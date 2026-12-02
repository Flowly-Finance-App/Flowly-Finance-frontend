import 'package:flutter/material.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_text_styles.dart';

/// Shows the e-sign dialog and returns the name the customer typed as their
/// electronic signature, or null if they cancelled.
///
/// The returned future completes only AFTER the dialog has fully animated out
/// and its widgets (text field, focus, keyboard) are gone. Callers can then
/// start network calls and refresh providers without those rebuilds racing
/// against a dialog that is still closing.
Future<String?> showEsignDialog(BuildContext context) async {
  final route = DialogRoute<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _EsignDialog(),
  );
  final name = await Navigator.of(context).push<String>(route);
  await route.completed;
  return name;
}

/// The dialog owns its TextEditingController and FocusNode. They are created in
/// initState and disposed in dispose(), i.e. only when the dialog is really
/// removed from the tree - never earlier by the caller.
class _EsignDialog extends StatefulWidget {
  const _EsignDialog();

  @override
  State<_EsignDialog> createState() => _EsignDialogState();
}

class _EsignDialogState extends State<_EsignDialog> {
  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  bool _agreed = false;

  bool get _canSign => _agreed && _nameController.text.trim().length >= 3;

  @override
  void dispose() {
    _nameFocus.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _close([String? result]) {
    // Hide the keyboard first so it is not still animating when the route goes.
    _nameFocus.unfocus();
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('E-sign loan agreement'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Type your full name as your electronic signature.',
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _nameController,
            focusNode: _nameFocus,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Full name'),
          ),
          const SizedBox(height: AppSpacing.sm),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _agreed,
            onChanged: (value) => setState(() => _agreed = value ?? false),
            title: Text(
              'I have read and agree to the loan agreement.',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _close,
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _canSign ? () => _close(_nameController.text.trim()) : null,
          child: const Text('Sign'),
        ),
      ],
    );
  }
}