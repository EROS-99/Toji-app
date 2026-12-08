import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/catalog.dart';
import '../data/illustrations.dart';
import '../data/poses.dart';
import '../logic/stats.dart';
import '../theme.dart';
import 'glass.dart';
import 'share_sheet.dart';

/// Résumé de séance : anneau de réussite, reps/temps, comparaison, records.
Future<void> showSummary(BuildContext context, Map<String, dynamic> d, {String? label, VoidCallback? onDelete}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.toji.bg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) {
      final c = ctx.toji;
      final ring = (d['ring'] as num?)?.toInt() ?? 0;
      final reps = (d['reps'] as num?)?.toInt() ?? 0, secs = (d['secs'] as num?)?.toInt() ?? 0;
      final records = List<String>.from(d['records'] ?? []);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            Text((label ?? 'Séance terminée').toUpperCase(), style: TextStyle(color: c.sub, fontSize: 12, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text('${d['title'] ?? ''}', style: Theme.of(ctx).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            SizedBox(
              width: 150,
              height: 150,
              child: CustomPaint(
                painter: RingPainter(ring / 100, c.accent1),
                child: Center(child: Text('$ring%', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700))),
              ),
            ),
            const SizedBox(height: 16),
            if (reps > 0) Text('$reps reps', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            if (secs > 0) Text(fmtSecs(secs), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            if (((d['kg'] as num?) ?? 0) > 0) Text('${d['kg']} kg soulevés', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            Text('${d['compare'] ?? ''}', style: TextStyle(color: c.sub, fontSize: 13)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _stat(ctx, d['minutes'] != null ? '${d['minutes']} min' : '—', 'durée')),
              const SizedBox(width: 10),
              Expanded(child: _stat(ctx, '${d['series'] ?? 0}', 'séries faites')),
            ]),
            if (records.isNotEmpty) ...[
              const SectionTitle('Records'),
              for (final r in records) Text('Nouveau record : $r', style: const TextStyle(color: Color(0xFF34D27B))),
            ],
            const SizedBox(height: 16),
            if (label == null) ...[
              GhostButton('Partager cette séance', onPressed: () => showShareSheet(ctx, name: '${d['title'] ?? 'Séance'}', template: {'kind': 'summary', 'name': d['title'], 'summary': d})),
              const SizedBox(height: 8),
            ],
            if (onDelete != null) ...[
              GhostButton('Supprimer cette séance', danger: true, onPressed: () {
                Navigator.pop(ctx);
                onDelete();
              }),
              const SizedBox(height: 8),
            ],
            PrimaryButton(label == null ? 'Terminer' : 'Fermer', onPressed: () => Navigator.pop(ctx)),
          ]),
        ),
      );
    },
  );
}

Widget _stat(BuildContext context, String v, String l) => Glass(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(children: [
        Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(l, style: TextStyle(fontSize: 11, color: context.toji.sub)),
      ]),
    );

class RingPainter extends CustomPainter {
  final double pct;
  final Color color;
  final double stroke;
  RingPainter(this.pct, this.color, {this.stroke = 11});
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final bg = Paint()
      ..color = const Color(0x2E7F7F7F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final fg = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, 2 * pi, false, bg);
    canvas.drawArc(r, -pi / 2, 2 * pi * pct.clamp(0, 1), false, fg);
  }

  @override
  bool shouldRepaint(RingPainter oldDelegate) => oldDelegate.pct != pct || oldDelegate.color != color;
}

/// Fiche technique d'un exercice
void showGuide(BuildContext context, String name, String? note) {
  final g = exerciseGuides[name] ?? moreGuides[name];
  final text = g != null
      ? g.tips + (note != null && note.isNotEmpty ? '\n\nTa note : $note' : '')
      : (note != null && note.isNotEmpty
          ? "Pas de schéma pour cet exercice (tu l'as créé toi-même) — voici ta note :\n\n$note"
          : "Pas de schéma pour cet exercice que tu as créé toi-même. Tu peux ajouter ta propre note technique en modifiant l'exercice dans Réglages.");
  final c = context.toji;
  String hex(Color col) => '#${[col.r, col.g, col.b].map((v) => (v * 255).round().toRadixString(16).padLeft(2, '0')).join()}';
  final svg = g == null
      ? null
      : (poses[g.pose] ?? morePoses[g.pose])
          ?.replaceAll('var(--accent1)', hex(c.accent1))
          .replaceAll('var(--sub)', hex(c.sub))
          .replaceAll('var(--glass-brd)', hex(Color.lerp(c.bg2, c.sub, 0.45)!));
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(name),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (svg != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: SvgPicture.string(svg, height: 120)),
          Text(text, style: const TextStyle(height: 1.5)),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Compris'))],
    ),
  );
}
