import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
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
