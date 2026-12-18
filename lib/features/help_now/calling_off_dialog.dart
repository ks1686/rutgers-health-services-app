import 'package:flutter/material.dart';

/// Shown instead of the dialer when this build has calling turned off.
Future<void> showCallingOffDialog(
  BuildContext context, {
  required bool crisisLine,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Calling is off in this test app'),
      scrollable: true,
      content: Text(
        crisisLine
            ? 'This test version does not open the phone for 911 or 988. '
                  'If you need help now, use your phone to call 911, or call '
                  'or text 988.'
            : 'This test version does not open the phone. If you need help '
                  'now, use your phone to call.',
        style: const TextStyle(fontSize: 18, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
