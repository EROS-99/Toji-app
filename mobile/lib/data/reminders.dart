import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models.dart';

const motivMessages = [
  "Pas d'excuse aujourd'hui",
  'Ton futur toi te remercie déjà',
  'Un jour de plus, une version plus forte',
  "Lève-toi, c'est l'heure de bosser",
  'La discipline bat la motivation',
  'Chaque séance compte, même les petites',
  'Personne ne devient fort en restant assis',
  "Tu l'as déjà fait, refais-le",
  "C'est maintenant que ça se joue",
  'Ne négocie pas avec toi-même, vas-y',
  "Ce n'est pas la force qui compte, c'est la volonté de continuer à se battre",
  'Le combat le plus dur, c\'est toujours contre toi-même',
  "Tant que tu tiens debout, tu n'as pas perdu",
  'Un champion ne se voit pas à la victoire, mais à ce qu\'il est prêt à encaisser',
  'Les coups font mal, abandonner fait plus mal sur la durée',
  "Avance, même si c'est un pas à la fois",
  "Celui qui ne repousse jamais ses limites n'en découvre jamais de nouvelles",
  "La douleur d'aujourd'hui est la puissance de demain",
  "Un guerrier ne compte pas les efforts qu'il reste à fournir",
  "Ton rival le plus coriace, c'est la version de toi d'hier",
  'On ne devient pas plus fort en évitant le combat',
  'Chaque rep est une brique posée sur ta détermination',
  "Il n'y a pas de raccourci, seulement de la régularité",
  'Les grands progrès sont invisibles jour après jour',
  'Reste debout une seconde de plus que ce que tu crois pouvoir',
  "Le talent sans travail s'arrête vite",
  "Ce que tu refuses de faire aujourd'hui, un autre le fera",
  'La force ne vient pas de ce que tu peux faire, mais de ce que tu pensais ne pas pouvoir faire',
  "Entraîne-toi comme si quelqu'un d'autre s'entraînait plus dur que toi",
  'Un pas en avant, même petit, reste un pas en avant',
  'Sois plus fort que ta meilleure excuse',
  "La vraie victoire, c'est de se présenter même sans envie",
  "Transforme la fatigue d'aujourd'hui en force de demain",
  'Rien ne remplace les heures que tu mets réellement dedans',
  "Ton corps peut, c'est ta tête qu'il faut convaincre",
  'On ne regrette jamais une séance faite, seulement celles ratées',
  'Garde la tête froide, laisse le corps encaisser',
  'Un jour sans effort est un jour sans progrès',
  "La discipline, c'est se choisir soi-même plutôt que le confort",
  "Le résultat vient après l'effort, jamais avant",
  'Reste fidèle à l\'objectif, même quand la motivation part',
];

/// Heure de rappel d'un jour (0 = dimanche), ou null si le rappel est coupé ce jour-là
String? reminderTime(AppSettings s, int day) {
  final enabled = (s.raw['notifEnabled'] as Map?)?['$day'] == true;
  if (!enabled) return null;
  return ((s.raw['notifTimes'] as Map?)?['$day'] as String?) ?? '19:00';
}

/// Rappels d'entraînement : notifications locales programmées chaque semaine,
/// elles arrivent même quand l'app est fermée.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ));
      _ready = true;
    } catch (e) {
      debugPrint('rappels: $e');
    }
  }

  /// Demande la permission. Retourne true si accordée.
  static Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission() ?? await ios?.requestPermissions(alert: true, sound: true, badge: true) ?? false;
    return ok;
  }

  /// Reprogramme tous les rappels selon les réglages et le programme
  static Future<void> reschedule(AppSettings s, Program prog) async {
    await init();
    if (!_ready) return;
    await _plugin.cancelAll();
    if (s.raw['notifOn'] != true) return;
    final rnd = Random();
    for (var d = 0; d < 7; d++) {
      final t = reminderTime(s, d);
      final day = prog.dayProgram(d);
      if (t == null || day.rest) continue;
      final parts = t.split(':');
      final when = _nextWeekday(d, int.tryParse(parts[0]) ?? 19, int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);
      await _plugin.zonedSchedule(
        100 + d,
        s.appName,
        '${motivMessages[rnd.nextInt(motivMessages.length)]} — ${day.name}',
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails('toji_rappels', 'Rappels de séance', channelDescription: "Rappel le jour d'une séance", importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  static tz.TZDateTime _nextWeekday(int day0, int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    while (d.weekday % 7 != day0 || !d.isAfter(now)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }
}
