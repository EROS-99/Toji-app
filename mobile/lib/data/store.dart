import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:uuid/uuid.dart';

import '../models.dart';
import 'catalog.dart';
import 'defaults.dart';
import 'reminders.dart';

// Mêmes clés que le localStorage de la version web
const _kSessions = 'forge_sessions', _kSettings = 'forge_settings', _kProgram = 'forge_program';
const _kDeleted = 'toji_pending_deletes', _kCustom = 'toji_custom_ex', _kOwner = 'toji_owner', _kActive = 'toji_active_session';

/// État global de l'app : séances, réglages, programme, catalogue, et synchronisation Supabase.
class AppStore extends ChangeNotifier {
  final SharedPreferences _prefs;
  final bool cloud; // false = sans Supabase (tests)
  AppStore(this._prefs, {this.cloud = true}) {
    _loadLocal();
  }

  SupabaseClient get _sb => Supabase.instance.client;
  User? get user => cloud ? _sb.auth.currentUser : null;

  List<Session> sessions = [];
  AppSettings settings = AppSettings.defaults();
  Program program = defaultProgram();
  List<CatalogExercise> custom = [];
  bool pendingOnboarding = false; // vrai juste après la création d'un compte

  List<CatalogExercise> get catalog => [...baseCatalog, ...custom];
  String get username => (user?.userMetadata?['username'] as String?) ?? (user?.email ?? '').split('@').first;

  // ---------- Local ----------
  void _loadLocal() {
    try {
      final s = _prefs.getString(_kSessions);
      sessions = s == null ? [] : (jsonDecode(s) as List).map((e) => Session.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      sessions = [];
    }
    try {
      final s = _prefs.getString(_kSettings);
      settings = s == null ? AppSettings.defaults() : AppSettings(Map<String, dynamic>.from(jsonDecode(s)));
    } catch (_) {
      settings = AppSettings.defaults();
    }
    try {
      final s = _prefs.getString(_kProgram);
      final j = s == null ? null : jsonDecode(s);
      program = (j is Map && j['templates'] != null && j['dayMap'] != null) ? Program.fromJson(Map<String, dynamic>.from(j)) : defaultProgram();
    } catch (_) {
      program = defaultProgram();
    }
    try {
      final s = _prefs.getString(_kCustom);
      custom = s == null ? [] : (jsonDecode(s) as List).map((e) => CatalogExercise.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      custom = [];
    }
  }

  void _saveSessionsLocal() => _prefs.setString(_kSessions, jsonEncode(sessions.map((s) => s.toJson()).toList()));
  void _saveSettingsLocal() => _prefs.setString(_kSettings, jsonEncode(settings.raw));
  void _saveProgramLocal() => _prefs.setString(_kProgram, jsonEncode(program.toJson()));
  void _saveCustomLocal() => _prefs.setString(_kCustom, jsonEncode(custom.map((c) => c.toJson()).toList()));

  // Petites préférences d'affichage (période du rapport, etc.), mêmes clés que le web
  String? pref(String key) => _prefs.getString(key);
  void setPref(String key, String value) {
    _prefs.setString(key, value);
    notifyListeners();
  }

  DayTemplate dayProgram(int weekday0) => program.dayProgram(weekday0);

  // ---------- Séances ----------
  Future<void> addSession(Session s) async {
    if (s.id.isEmpty) s.id = const Uuid().v4();
    sessions.add(s);
    sessions.sort((a, b) => a.date.compareTo(b.date));
    _saveSessionsLocal();
    notifyListeners();
    await _pushSessions([s]);
  }

  Future<void> deleteSession(Session s) async {
    sessions.removeWhere((x) => x.id == s.id);
    _saveSessionsLocal();
    notifyListeners();
    // Gardée en attente : si l'envoi échoue (hors connexion), on réessaie à la prochaine synchro,
    // sinon la séance supprimée reviendrait depuis le compte.
    final pending = {...?_prefs.getStringList(_kDeleted), s.id};
    await _prefs.setStringList(_kDeleted, pending.toList());
    await _flushDeletes();
  }

  Future<void> _flushDeletes() async {
    final pending = _prefs.getStringList(_kDeleted) ?? [];
    if (user == null || pending.isEmpty) return;
    try {
      await _sb.from('sessions').delete().inFilter('id', pending);
      await _prefs.remove(_kDeleted);
    } catch (e) {
      debugPrint('suppression séance: $e');
    }
  }

  // ---------- Réglages ----------
  void updateSettings(void Function(AppSettings s) change) {
    change(settings);
    _saveSettingsLocal();
    notifyListeners();
    pushSettings();
    _reschedule();
  }

  void updateProgram(void Function(Program p) change) {
    change(program);
    _saveProgramLocal();
    notifyListeners();
    pushSettings(withProgram: true);
    _reschedule();
  }

  void _reschedule() {
    if (cloud) Reminders.reschedule(settings, program);
  }

  /// Efface tout l'historique (téléphone et compte)
  Future<void> resetHistory() async {
    final ids = sessions.map((s) => s.id).where((id) => id.isNotEmpty).toList();
    sessions = [];
    _saveSessionsLocal();
    notifyListeners();
    if (ids.isEmpty) return;
    await _prefs.setStringList(_kDeleted, {...?_prefs.getStringList(_kDeleted), ...ids}.toList());
    await _flushDeletes();
  }

  /// Sauvegarde complète en JSON (même forme que l'export web, plus le programme)
  Map<String, dynamic> exportData() => {
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'settings': settings.raw,
        'customEx': custom.map((c) => c.toJson()).toList(),
        'prog': program.toJson(),
      };

  /// Import d'une sauvegarde (web ou app) : les séances déjà présentes ne sont pas doublées.
  /// Retourne le nombre de séances ajoutées.
  Future<int> importData(Map<String, dynamic> data) async {
    final incoming = ((data['sessions'] as List?) ?? []).map((e) => Session.fromJson(Map<String, dynamic>.from(e))).toList();
    final known = sessions.map((s) => s.date.toUtc().toIso8601String()).toSet();
    final knownIds = sessions.map((s) => s.id).toSet();
    final added = incoming.where((s) => !knownIds.contains(s.id) && !known.contains(s.date.toUtc().toIso8601String())).toList();
    for (final s in added) {
      if (s.id.isEmpty) s.id = const Uuid().v4();
    }
    sessions = [...sessions, ...added]..sort((a, b) => a.date.compareTo(b.date));
    _saveSessionsLocal();
    if (data['settings'] is Map) {
      settings = AppSettings({...settings.raw, ...Map<String, dynamic>.from(data['settings'])}..remove('bgImage'));
      _saveSettingsLocal();
    }
    if (data['customEx'] is List) {
      final names = custom.map((c) => c.n).toSet();
      custom.addAll((data['customEx'] as List).map((e) => CatalogExercise.fromJson(Map<String, dynamic>.from(e))).where((c) => !names.contains(c.n)));
      _saveCustomLocal();
    }
    final prog = data['prog'];
    if (prog is Map && prog['templates'] != null && prog['dayMap'] != null) {
      program = Program.fromJson(Map<String, dynamic>.from(prog));
      _saveProgramLocal();
    }
    notifyListeners();
    await _pushSessions(added);
    await pushSettings();
    _reschedule();
    return added.length;
  }

  // Photo de fond (gardée sur ce téléphone seulement)
  String? get backgroundPath => _prefs.getString('toji_bg_path');
  Future<void> setBackground(String? path) async {
    path == null ? await _prefs.remove('toji_bg_path') : await _prefs.setString('toji_bg_path', path);
    notifyListeners();
  }

  void addCustomExercise(CatalogExercise ex) {
    custom.add(ex);
    _saveCustomLocal();
    notifyListeners();
    pushSettings();
  }

  void removeCustomExercise(String name) {
    custom.removeWhere((c) => c.n == name);
    _saveCustomLocal();
    notifyListeners();
    pushSettings();
  }

  // ---------- Séance en cours (pour ne rien perdre si l'app est fermée) ----------
  void saveActive(Map<String, dynamic> data) => _prefs.setString(_kActive, jsonEncode(data));
  Map<String, dynamic>? loadActive() {
    try {
      final s = _prefs.getString(_kActive);
      return s == null ? null : Map<String, dynamic>.from(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }

  void clearActive() => _prefs.remove(_kActive);

  // ---------- Synchronisation Supabase (mêmes tables que le web) ----------
  Future<void> _pushSessions(List<Session> list) async {
    if (user == null || list.isEmpty) return;
    try {
      await _sb.from('sessions').upsert(list.map((s) => s.toRow()).toList());
    } on PostgrestException catch (e) {
      if (e.message.toLowerCase().contains('summary')) {
        await _sb.from('sessions').upsert(list.map((s) => s.toRow()..remove('summary')).toList());
      } else {
        debugPrint('sync sessions: ${e.message}');
      }
    } catch (e) {
      debugPrint('sync sessions: $e');
    }
  }

  // Le programme est toujours envoyé avec les réglages, sinon un simple changement
  // de réglage effacerait le programme enregistré dans le compte.
  Future<void> pushSettings({bool withProgram = true}) async {
    if (user == null) return;
    final data = Map<String, dynamic>.from(settings.raw)..remove('bgImage');
    data['customEx'] = custom.map((c) => c.toJson()).toList();
    if (withProgram) data['prog'] = program.toJson();
    try {
      await _sb.from('settings').upsert({'data': data}, onConflict: 'user_id');
    } catch (e) {
      debugPrint('sync settings: $e');
    }
  }

  Future<void> pullFromCloud() async {
    if (user == null) return;
    // 0. Les suppressions en attente partent d'abord
    await _flushDeletes();
    // 1. On envoie les séances locales (sans rien supprimer)
    for (final s in sessions) {
      if (s.id.isEmpty) s.id = const Uuid().v4();
    }
    await _pushSessions(sessions);
    // 2. Puis on reprend la version du compte
    try {
      final rows = await _sb.from('sessions').select().order('date');
      final cloudList = (rows as List).map((r) => Session.fromJson(Map<String, dynamic>.from(r))).toList();
      // On garde aussi les séances du téléphone que le compte n'a pas encore reçues
      // (envoi raté hors connexion) : rien n'est jamais perdu.
      final ids = cloudList.map((s) => s.id).toSet();
      final stillDeleting = (_prefs.getStringList(_kDeleted) ?? []).toSet();
      final notSent = sessions.where((s) => !ids.contains(s.id)).toList();
      sessions = [...cloudList.where((s) => !stillDeleting.contains(s.id)), ...notSent]..sort((a, b) => a.date.compareTo(b.date));
      _saveSessionsLocal();
    } catch (e) {
      debugPrint('pull sessions: $e');
    }
    // 3. Réglages, programme et exercices perso
    try {
      final row = await _sb.from('settings').select('data').maybeSingle();
      final cloud = row?['data'] as Map?;
      if (cloud != null && cloud.isNotEmpty) {
        final data = Map<String, dynamic>.from(cloud);
        if (data['customEx'] is List) {
          custom = (data['customEx'] as List).map((e) => CatalogExercise.fromJson(Map<String, dynamic>.from(e))).toList();
          _saveCustomLocal();
        }
        final prog = data['prog'];
        if (prog is Map && prog['templates'] != null && prog['dayMap'] != null) {
          program = Program.fromJson(Map<String, dynamic>.from(prog));
          _saveProgramLocal();
        }
        data
          ..remove('customEx')
          ..remove('prog');
        if (data.isNotEmpty) {
          settings = AppSettings(data);
          _saveSettingsLocal();
        }
      } else {
        await pushSettings();
      }
    } catch (e) {
      debugPrint('pull settings: $e');
    }
    notifyListeners();
    _reschedule();
  }

  /// Appelé après connexion : les données d'un autre compte ne passent jamais dans celui-ci.
  Future<void> afterLogin() async {
    final u = user;
    if (u == null) return;
    final owner = _prefs.getString(_kOwner);
    if (owner != u.id) {
      var accountHasData = false;
      if (owner == null) {
        try {
          final res = await _sb.from('sessions').select('id').limit(1);
          accountHasData = (res as List).isNotEmpty;
        } catch (_) {}
      }
      if (owner != null || accountHasData) _clearLocalData();
      await _prefs.setString(_kOwner, u.id);
    }
    await pullFromCloud();
  }

  Future<void> logout() async {
    await _sb.auth.signOut();
    _clearLocalData();
    notifyListeners();
  }

  void _clearLocalData() {
    for (final k in [_kSessions, _kCustom, _kSettings, _kDeleted, _kActive]) {
      _prefs.remove(k);
    }
    sessions = [];
    custom = [];
    settings = AppSettings.defaults();
  }
}
