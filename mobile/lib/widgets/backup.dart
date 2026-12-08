import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/store.dart';
import 'glass.dart';

/// Exporte toutes les données dans un fichier JSON et ouvre le menu de partage
/// (Drive, WhatsApp, e-mail, Fichiers…)
Future<void> exportBackup(BuildContext context, AppStore store) async {
  final dir = await getTemporaryDirectory();
  final date = DateTime.now().toIso8601String().substring(0, 10);
  final file = File('${dir.path}/toji-sauvegarde-$date.json');
  await file.writeAsString(const JsonEncoder.withIndent('  ').convert(store.exportData()));
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: 'Sauvegarde TOJI du $date'));
}

/// Importe une sauvegarde (fichier de la version web ou de l'app)
Future<void> importBackup(BuildContext context, AppStore store) async {
  final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true);
  final bytes = res?.files.single.bytes;
  if (bytes == null) return;
  try {
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map) throw const FormatException();
    final n = await store.importData(Map<String, dynamic>.from(data));
    if (context.mounted) showToast(context, 'Import réussi : $n séance(s) ajoutée(s), ${store.sessions.length} au total.');
  } catch (_) {
    if (context.mounted) showToast(context, 'Fichier invalide.');
  }
}

/// Choisit une photo de fond dans la galerie (copiée dans l'app)
Future<void> pickBackground(AppStore store) async {
  final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
  if (img == null) return;
  final dir = await getApplicationDocumentsDirectory();
  final dest = '${dir.path}/fond_${DateTime.now().millisecondsSinceEpoch}${img.path.contains('.') ? img.path.substring(img.path.lastIndexOf('.')) : '.jpg'}';
  await File(img.path).copy(dest);
  final old = store.backgroundPath;
  await store.setBackground(dest);
  if (old != null) {
    try {
      await File(old).delete();
    } catch (_) {}
  }
}
