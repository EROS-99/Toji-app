import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const formatLabels = {
  'total': 'Total de reps',
  'max': 'Maximum en une série',
  'pyramid': 'Pyramide descendante',
  'tours': 'Tours complets',
};

const formatOptions = {
  'total': 'Total de reps (le plus de reps au total)',
  'max': 'Maximum en une série',
  'pyramid': "Pyramide descendante (20, 19, 18... jusqu'à 1)",
  'tours': 'Tours complets (un tour = un enchaînement)',
};

/// Une ligne de la table Supabase « challenges »
class Challenge {
  final String id, fromUser, toUser, title, format, status;
  final String exName, exDesc;
  final String? link;
  final int? fromScore, toScore;
  final DateTime? deadline;

  Challenge.fromRow(Map<String, dynamic> r)
      : id = r['id'].toString(),
        fromUser = r['from_user'] as String,
        toUser = r['to_user'] as String,
        title = r['title'] as String? ?? '',
        format = r['format'] as String? ?? 'total',
        status = r['status'] as String? ?? 'pending',
        exName = ((r['exercises'] as List?)?.firstOrNull as Map?)?['n'] as String? ?? '',
        exDesc = ((r['exercises'] as List?)?.firstOrNull as Map?)?['desc'] as String? ?? '',
        link = r['reference_link'] as String?,
        fromScore = (r['from_score'] as num?)?.toInt(),
        toScore = (r['to_score'] as num?)?.toInt(),
        deadline = r['deadline'] == null ? null : DateTime.tryParse(r['deadline'].toString());

  bool get isLate => deadline != null && deadline!.isBefore(DateTime.now()) && status != 'done';
  bool get deletable => const ['done', 'refused', 'expired'].contains(status) || (status == 'accepted' && isLate);
}

enum ChallengeSection { received, active, sent, finished, none }

ChallengeSection sectionOf(Challenge c, String me) {
  if (c.status == 'pending' && c.toUser == me) return ChallengeSection.received;
  if (c.status == 'pending' && c.fromUser == me) return ChallengeSection.sent;
  if (c.status == 'accepted') return ChallengeSection.active;
  if (const ['done', 'refused', 'expired'].contains(c.status)) return ChallengeSection.finished;
  return ChallengeSection.none;
}

/// Résultat d'un défi terminé, vu par « moi »
String resultText(Challenge c, String me, String otherName) {
  final mine = c.fromUser == me ? c.fromScore : c.toScore;
  final theirs = c.fromUser == me ? c.toScore : c.fromScore;
  if (mine == null || theirs == null) return '';
  return mine > theirs ? 'Tu gagnes !' : (mine < theirs ? '$otherName gagne.' : 'Égalité.');
}

/// Accès aux défis (mêmes tables et fonctions Supabase que la version web)
class ChallengeService extends ChangeNotifier {
  SupabaseClient get _sb => Supabase.instance.client;
  String? get me => _sb.auth.currentUser?.id;

  List<Challenge> list = [];
  Map<String, String> names = {};
  bool loading = false;
  String? error;
  RealtimeChannel? _channel;

  String nameOf(String id) => id == me ? 'Toi' : (names[id] ?? 'Un ami');

  Future<void> load() async {
    final uid = me;
    if (uid == null) return;
    loading = true;
    notifyListeners();
    try {
      final rows = await _sb.from('challenges').select().order('created_at', ascending: false);
      var data = (rows as List).map((r) => Challenge.fromRow(Map<String, dynamic>.from(r))).toList();
      // Délai dépassé : le défi accepté passe en « expiré »
      final late = data.where((c) => c.status == 'accepted' && c.deadline != null && c.deadline!.isBefore(DateTime.now())).map((c) => c.id).toList();
      if (late.isNotEmpty) {
        await _sb.from('challenges').update({'status': 'expired'}).inFilter('id', late);
        final again = await _sb.from('challenges').select().order('created_at', ascending: false);
        data = (again as List).map((r) => Challenge.fromRow(Map<String, dynamic>.from(r))).toList();
      }
      final ids = {for (final c in data) ...[c.fromUser, c.toUser]}..remove(uid);
      if (ids.isNotEmpty) {
        final res = await _sb.rpc('usernames_for', params: {'p_ids': ids.toList()});
        names = {for (final n in (res as List? ?? [])) n['user_id'] as String: n['username'] as String};
      }
      list = data;
      error = null;
      _ensureRealtime(uid);
    } catch (e) {
      error = 'Impossible de charger les défis.';
      debugPrint('défis: $e');
    }
    loading = false;
    notifyListeners();
  }

  void _ensureRealtime(String uid) {
    if (_channel != null) return;
    _channel = _sb
        .channel('defis-$uid')
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'challenges', callback: (_) => load())
        .subscribe();
  }

  /// Envoie un défi. Retourne un message à afficher.
  Future<String> send({required String pseudo, required String title, required String format, required String exName, String desc = '', String link = ''}) async {
    final uid = me;
    if (uid == null) return "Connecte-toi d'abord.";
    if (pseudo.isEmpty || title.isEmpty || exName.isEmpty) return 'Pseudo, titre et exercice sont obligatoires.';
    if (link.isNotEmpty && !link.startsWith('https://')) return 'Le lien doit commencer par https://';
    try {
      final found = await _sb.rpc('find_user_by_username', params: {'p_name': pseudo}) as List?;
      if (found == null || found.isEmpty) return 'Aucun compte avec ce pseudo exact.';
      final other = found.first;
      if (other['user_id'] == uid) return 'Tu ne peux pas te défier toi-même.';
      final created = await _sb
          .from('challenges')
          .insert({
            'from_user': uid,
            'to_user': other['user_id'],
            'title': title,
            'format': format,
            'exercises': [
              {'n': exName, 'desc': desc}
            ],
            'reference_link': link.isEmpty ? null : link,
            'status': 'pending',
          })
          .select('id')
          .single();
      // Le serveur prévient le destinataire (notification push)
      _sb.functions.invoke('notify-challenge', body: {'challenge_id': created['id']}).catchError((e) {
        debugPrint('notify: $e');
        return FunctionResponse(status: 0);
      });
      await load();
      return 'Défi envoyé à ${other['username']} !';
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<String?> respond(String id, bool accept) => _run(() => _sb.from('challenges').update({'status': accept ? 'accepted' : 'refused'}).eq('id', id));

  Future<String?> delete(String id) => _run(() => _sb.from('challenges').delete().eq('id', id));

  Future<String?> submitScore(String id, int value) => _run(() async {
        final c = Challenge.fromRow(Map<String, dynamic>.from(await _sb.from('challenges').select().eq('id', id).single()));
        final isSender = c.fromUser == me;
        final otherVal = isSender ? c.toScore : c.fromScore;
        await _sb.from('challenges').update({isSender ? 'from_score' : 'to_score': value, 'status': otherVal != null ? 'done' : 'accepted'}).eq('id', id);
      });

  Future<String?> _run(Future<void> Function() f) async {
    try {
      await f();
      await load();
      return null;
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}
