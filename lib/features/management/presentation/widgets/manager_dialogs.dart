import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/usecases/management_usecases.dart';

/// Asks before something that affects someone else.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('confirm-action'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return sure ?? false;
}

/// Asks for a reason the person affected will read. Null if cancelled.
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReasonDialog(title: title, message: message, action: action),
);

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.action,
  });

  final String title;
  final String message;
  final String action;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          AppSpacing.gapMd,
          TextFormField(
            key: const Key('reason-field'),
            controller: _reason,
            autofocus: true,
            maxLines: 2,
            maxLength: ManagementRules.maxReason,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Reason'),
            validator: ManagementRules.reason,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        key: const Key('confirm-reason'),
        onPressed: () {
          if (_formKey.currentState!.validate()) {
            Navigator.pop(context, _reason.text.trim());
          }
        },
        child: Text(widget.action),
      ),
    ],
  );
}
