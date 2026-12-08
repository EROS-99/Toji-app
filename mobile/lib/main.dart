import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'data/active_session.dart';
import 'data/challenges.dart';
import 'data/reminders.dart';
import 'data/sharing.dart';
import 'data/store.dart';
import 'data/updates.dart';
import 'logic/stats.dart';
import 'screens/auth_screen.dart';
import 'screens/defis_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/session_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/suivi_tab.dart';
import 'theme.dart';
import 'widgets/calendar_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  // ignore: deprecated_member_use
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  final prefs = await SharedPreferences.getInstance();
  await Reminders.init();
  final store = AppStore(prefs);
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: store),
      ChangeNotifierProvider(create: (_) => ActiveSession(store)),
      ChangeNotifierProvider(create: (_) => ChallengeService()),
      ChangeNotifierProvider(create: (_) => SharingService()),
    ],
    child: const TojiApp(),
  ));
}

class TojiApp extends StatelessWidget {
  const TojiApp({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.select<AppStore, (bool, String, String)>((s) => (s.settings.light, s.settings.palette, s.settings.appName));
    return MaterialApp(
      title: '${st.$3} · Suivi d\'entraînement',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(light: st.$1, paletteId: st.$2),
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, _) => Supabase.instance.client.auth.currentUser == null ? const AuthScreen() : const _Shell(),
      ),
    );
  }
}

class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> with WidgetsBindingObserver {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Au démarrage déjà connecté : on synchronise avec le compte
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final store = context.read<AppStore>();
      await store.afterLogin();
      _checkUpdate();
      // Juste après la création du compte : questionnaire pour construire le programme
      if (mounted && store.pendingOnboarding && store.settings.raw['onboarded'] != true) {
        store.pendingOnboarding = false;
        Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen()));
      }
    });
  }

  // Nouvelle version sur GitHub : on propose de la télécharger (les données restent dans le compte)
  Future<void> _checkUpdate() async {
    final u = await checkForUpdate();
    if (u == null || !mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nouvelle version ${u.version} disponible'),
        content: SingleChildScrollView(
          child: Text(
            '${u.notes.isNotEmpty ? '${u.notes}\n\n' : ''}Télécharge-la puis ouvre le fichier pour l’installer. Tes séances et réglages sont gardés dans ton compte.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Plus tard')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(u.apkUrl), mode: LaunchMode.externalApplication);
            },
            child: const Text('Mettre à jour'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Retour dans l'app (après minuit par ex.) : l'accueil se met à jour et on renvoie ce qui attendait
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      context.read<AppStore>().pullFromCloud();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final appName = context.select<AppStore, String>((s) => s.settings.appName);
    final store = context.watch<AppStore>();
    final streak = computeStreak(store.sessions, store.program);
    final bg = store.backgroundPath;
    final pages = [
      HomeScreen(openSession: () => setState(() => tab = 1)),
      SessionTab(goHome: () => setState(() => tab = 0)),
      const SuiviTab(),
      const DefisScreen(),
      const SettingsScreen(),
    ];
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(center: const Alignment(-0.7, -1), radius: 1.4, colors: [c.bg2, c.bg1]),
        image: bg == null || !File(bg).existsSync()
            ? null
            : DecorationImage(image: FileImage(File(bg)), fit: BoxFit.cover, colorFilter: ColorFilter.mode(c.bg1.withValues(alpha: 0.7), BlendMode.srcOver)),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(appName, style: Theme.of(context).textTheme.titleLarge),
          actions: [
            // Flamme de série : vive, en attente (séance d'hier à rattraper) ou éteinte
            TextButton.icon(
              onPressed: () => showStreakCalendar(context),
              icon: Icon(Icons.local_fire_department,
                  color: streak.streak == 0 ? c.sub : (streak.pendingDay != null ? const Color(0xFFF5A524) : const Color(0xFFFF7A3D))),
              label: Text('${streak.streak}', style: TextStyle(color: c.text, fontWeight: FontWeight.w700)),
            ),
            IconButton(
              icon: Icon(context.select<AppStore, bool>((s) => s.settings.light) ? Icons.light_mode : Icons.dark_mode),
              onPressed: () => context.read<AppStore>().updateSettings((s) => s.light = !s.light),
            ),
          ],
        ),
        body: SafeArea(child: IndexedStack(index: tab, children: pages)),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          backgroundColor: c.bg2,
          indicatorColor: c.accent1,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Accueil'),
            NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Séance'),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Suivi'),
            NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'Défis'),
            NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Réglages'),
          ],
        ),
      ),
    );
  }
}
