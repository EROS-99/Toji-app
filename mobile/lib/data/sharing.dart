import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;

import '../config.dart';

/// Une séance (ou un résumé) reçue d'un ami — table Supabase « shared_sessions »
class SharedItem {
  final String id, name, fromName;
  final Map<String, dynamic> template;
  SharedItem.fromRow(Map<String, dynamic> r)
      : id = r['id'].toString(),
        name = r['name'] as String? ?? 'Séance',
        fromName = r['from_name'] as String? ?? 'un ami',
        template = Map<String, dynamic>.from(r['template'] as Map? ?? {});

  bool get isSummary => template['kind'] == 'summary';
  Map<String, dynamic> get summary => Map<String, dynamic>.from(template['summary'] as Map? ?? {});
  int get exerciseCount => (template['ex'] as List?)?.length ?? 0;
}

/// Lien de partage : même adresse que la version web, pour qu'il marche partout
String shareUrl(String token) => '$passwordResetRedirect?share=$token';

/// Accepte un lien complet ou le code seul
String? tokenFromInput(String input) {
  final t = input.trim();
  if (t.isEmpty) return null;
  final uri = Uri.tryParse(t);
  final q = uri?.queryParameters['share'];
  if (q != null && q.isNotEmpty) return q;
  return RegExp(r'^[0-9a-f]{16,64}$').hasMatch(t) ? t : null;
}

String _newToken() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

class SharingService extends ChangeNotifier {
  SupabaseClient get _sb => Supabase.instance.client;
  User? get _me => _sb.auth.currentUser;
  String get _myName => (_me?.userMetadata?['username'] as String?) ?? (_me?.email ?? '').split('@').first;

  List<SharedItem> inbox = [];

  /// Envoie à un ami par pseudo exact. Retourne le message à afficher.
  Future<String> sendTo(String pseudo, Map<String, dynamic> template, String name) async {
    final me = _me;
    if (me == null) return "Connecte-toi d'abord.";
    if (pseudo.trim().isEmpty) return 'Entre un pseudo.';
    try {
      final found = await _sb.rpc('find_user_by_username', params: {'p_name': pseudo.trim()}) as List?;
      if (found == null || found.isEmpty) return 'Aucun compte avec ce pseudo exact.';
      if (found.first['user_id'] == me.id) return "Tu ne peux pas t'envoyer ta propre séance.";
      await _sb.from('shared_sessions').insert({
        'from_user': me.id,
        'from_name': _myName,
        'to_user': found.first['user_id'],
        'name': name,
        'template': template,
      });
      return 'Séance envoyée à ${found.first['username']} !';
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  /// Crée un lien de partage. Retourne le code (token), ou null en cas d'erreur.
  Future<String?> createLink(Map<String, dynamic> template, String name) async {
    final me = _me;
    if (me == null) return null;
    final token = _newToken();
    try {
      await _sb.from('shared_sessions').insert({'from_user': me.id, 'from_name': _myName, 'token': token, 'name': name, 'template': template});
      return token;
    } catch (e) {
      debugPrint('lien: $e');
      return null;
    }
  }

  Future<bool> revokeLink(String token) async {
    try {
      await _sb.from('shared_sessions').delete().eq('token', token);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<SharedItem?> fromToken(String token) async {
    try {
      final data = await _sb.rpc('get_shared_by_token', params: {'p_token': token}) as List?;
      if (data == null || data.isEmpty) return null;
      return SharedItem.fromRow(Map<String, dynamic>.from(data.first));
    } catch (_) {
      return null;
    }
  }

  Future<void> loadInbox() async {
    final me = _me;
    if (me == null) return;
    try {
      final rows = await _sb.from('shared_sessions').select().eq('to_user', me.id).eq('status', 'pending').order('created_at', ascending: false);
      inbox = (rows as List).map((r) => SharedItem.fromRow(Map<String, dynamic>.from(r))).toList();
    } catch (e) {
      debugPrint('boîte de réception: $e');
      inbox = [];
    }
    notifyListeners();
  }

  Future<String?> respond(String id, bool accepted) async {
    try {
      await _sb.from('shared_sessions').update({'status': accepted ? 'accepted' : 'refused'}).eq('id', id);
      await loadInbox();
      return null;
    } catch (e) {
      return 'Erreur : $e';
    }
  }
}
