import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../config.dart';

class UpdateInfo {
  final String version, notes, apkUrl;
  UpdateInfo(this.version, this.notes, this.apkUrl);
}

/// Compare deux versions « 1.2.3 » : vrai si [remote] est plus récente que [local]
bool isNewer(String remote, String local) {
  List<int> parts(String v) => v.replaceFirst(RegExp(r'^v'), '').split('+').first.split('.').map((x) => int.tryParse(x) ?? 0).toList();
  final r = parts(remote), l = parts(local);
  for (var i = 0; i < 3; i++) {
    final a = i < r.length ? r[i] : 0, b = i < l.length ? l[i] : 0;
    if (a != b) return a > b;
  }
  return false;
}

/// Regarde la dernière version publiée sur GitHub. Retourne null si l'app est à jour
/// (ou si on ne peut pas vérifier : pas de réseau, iPhone…).
Future<UpdateInfo?> checkForUpdate() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final req = await client.getUrl(Uri.parse('https://api.github.com/repos/$updateRepo/releases/latest'));
    req.headers.set('Accept', 'application/vnd.github+json');
    final res = await req.close();
    if (res.statusCode != 200) return null;
    final j = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
    client.close();
    final tag = j['tag_name'] as String? ?? '';
    final local = (await PackageInfo.fromPlatform()).version;
    if (!isNewer(tag, local)) return null;
    final assets = (j['assets'] as List? ?? []).cast<Map>();
    final apk = assets.where((a) => (a['name'] as String? ?? '').endsWith('.apk')).firstOrNull;
    final url = apk?['browser_download_url'] as String? ?? j['html_url'] as String? ?? '';
    if (url.isEmpty) return null;
    return UpdateInfo(tag.replaceFirst(RegExp(r'^v'), ''), j['body'] as String? ?? '', url);
  } catch (e) {
    debugPrint('mise à jour: $e');
    return null;
  }
}

/// Télécharge l'APK dans l'app puis ouvre l'installateur d'Android.
/// Si ça échoue, on retombe sur le téléchargement par le navigateur.
Future<void> showUpdateProgress(BuildContext context, UpdateInfo u) async {
  final events = OtaUpdate().execute(u.apkUrl, destinationFilename: 'toji-${u.version}.apk').asBroadcastStream();
  var fallback = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StreamBuilder<OtaEvent>(
      stream: events,
      builder: (ctx, snap) {
        final e = snap.data;
        if (snap.hasError || (e != null && e.status != OtaStatus.DOWNLOADING && e.status != OtaStatus.INSTALLING)) {
          fallback = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(ctx).maybePop());
        }
        if (e?.status == OtaStatus.INSTALLING) {
          WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(ctx).maybePop());
        }
        final pct = e?.status == OtaStatus.DOWNLOADING ? (int.tryParse(e?.value ?? '') ?? 0) : 0;
        return AlertDialog(
          title: const Text('Téléchargement de la mise à jour'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: pct > 0 ? pct / 100 : null),
            const SizedBox(height: 12),
            Text(pct > 0 ? '$pct %' : 'Démarrage…'),
          ]),
        );
      },
    ),
  );
  if (fallback) await launchUrl(Uri.parse(u.apkUrl), mode: LaunchMode.externalApplication);
}
