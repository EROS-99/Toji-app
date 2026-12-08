import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Minuteur plein écran (gainage ou repos). Retourne le nombre de secondes tenues.
Future<int> showTimer(BuildContext context, {required int seconds, required String label}) async {
  final r = await showDialog<int>(context: context, barrierDismissible: false, builder: (_) => _TimerDialog(seconds, label));
  return r ?? 0;
}

class _TimerDialog extends StatefulWidget {
  final int seconds;
  final String label;
  const _TimerDialog(this.seconds, this.label);
  @override
  State<_TimerDialog> createState() => _TimerDialogState();
}

class _TimerDialogState extends State<_TimerDialog> {
  late int left = widget.seconds, initial = widget.seconds;
  Timer? t;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    t?.cancel();
    paused = false;
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => left--);
      if (left <= 0) {
        t?.cancel();
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.heavyImpact();
        Navigator.pop(context, initial);
      }
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    Widget small(String l, VoidCallback f) => OutlinedButton(
          onPressed: f,
          style: OutlinedButton.styleFrom(foregroundColor: c.text, side: BorderSide(color: c.glassBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: Text(l),
        );
    return AlertDialog(
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(widget.label, style: TextStyle(letterSpacing: 1.5, color: c.sub, fontSize: 13)),
        const SizedBox(height: 10),
        Text('${left.clamp(0, 99999)}', style: Theme.of(context).textTheme.headlineSmall!.copyWith(fontSize: 72, color: c.accent1)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          small('−5', () => setState(() {
                left = (left - 5).clamp(5, 99999);
                initial = (initial - 5).clamp(5, 99999);
              })),
          const SizedBox(width: 8),
          small(paused ? 'Reprendre' : 'Pause', () {
            if (paused) {
              _start();
            } else {
              t?.cancel();
            }
            setState(() => paused = !paused);
          }),
          const SizedBox(width: 8),
          small('+5', () => setState(() {
                left += 5;
                initial += 5;
              })),
        ]),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            t?.cancel();
            Navigator.pop(context, (initial - left.clamp(0, 99999)).clamp(0, 99999));
          },
          child: const Text('Arrêter'),
        ),
      ]),
    );
  }
}
