import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'buttons.dart';

/// Asks before a destructive or leaving action (delete all data, leave
/// coaching). [confirmLabel] names the action, e.g. "Delete all my data";
/// never a bare "OK". Resolves `true` only when confirmed.
Future<bool> showAppDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool primaryConfirm = false,
}) async =>
    await askAppDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      primaryConfirm: primaryConfirm,
    ) ??
    false;

/// [showAppDialog] for a question whose answer is kept: `true` for
/// [confirmLabel], `false` for [cancelLabel], and `null` when the dialog
/// goes away with neither tapped (a tap on the scrim, Back), so a
/// dismissal is never taken as the answer.
Future<bool?> askAppDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool primaryConfirm = false,
}) => showDialog<bool>(
  context: context,
  builder: (context) => AppDialog(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    primaryConfirm: primaryConfirm,
    onConfirm: () => Navigator.of(context).pop(true),
    onCancel: () => Navigator.of(context).pop(false),
  ),
);

class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.cancelLabel = 'Cancel',
    this.primaryConfirm = false,
  });

  final String cancelLabel;

  final String title;
  final String message;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// Confirm is the black main button (D54) rather than the grey one:
  /// delete all data, where the dialog exists only for that action (U3).
  final bool primaryConfirm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One scrolling column, title and buttons included: at the largest
    // text sizes a pinned title and buttons leave no room (NF-8).
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              namesRoute: true,
              header: true,
              child: Text(title, style: theme.dialogTheme.titleTextStyle),
            ),
            const SizedBox(height: Spacing.m),
            Text(message, style: theme.dialogTheme.contentTextStyle),
            const SizedBox(height: Spacing.xl),
            if (primaryConfirm)
              PrimaryButton(label: confirmLabel, onPressed: onConfirm)
            else
              SecondaryButton(label: confirmLabel, onPressed: onConfirm),
            const SizedBox(height: Spacing.s),
            SecondaryButton(
              label: cancelLabel,
              onPressed: onCancel,
              outlined: true,
            ),
          ],
        ),
      ),
    );
  }
}
