import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Carte « verre dépoli », l'élément de base du design TOJI
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    return Padding(
      padding: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: double.infinity,
            padding: padding,
            decoration: BoxDecoration(color: c.glass, border: Border.all(color: c.glassBorder), borderRadius: BorderRadius.circular(22)),
            child: child,
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const PrimaryButton(this.label, {super.key, this.onPressed});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: context.toji.accent1,
            foregroundColor: const Color(0xFF0B0E17),
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          onPressed: onPressed,
          child: Text(label),
        ),
      );
}

class GhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool danger;
  const GhostButton(this.label, {super.key, this.onPressed, this.danger = false});
  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: danger ? TojiColors.danger.withValues(alpha: 0.18) : c.glass,
          foregroundColor: danger ? TojiColors.danger : c.text,
          side: BorderSide(color: danger ? TojiColors.danger.withValues(alpha: 0.4) : c.glassBorder),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text(text.toUpperCase(), style: TextStyle(fontSize: 13, letterSpacing: 1, color: context.toji.sub)),
      );
}

class DayPill extends StatelessWidget {
  final String text;
  const DayPill(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: context.toji.accent1, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B0E17))),
      );
}

void showToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating, duration: const Duration(milliseconds: 2200)));
}

Future<bool> confirmDialog(BuildContext context, String message, {String yes = 'Oui', String no = 'Annuler'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ),
  );
  return r == true;
}
