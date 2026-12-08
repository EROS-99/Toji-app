import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/glass.dart';

enum _Mode { login, signup, reset }

/// Connexion / création de compte / mot de passe oublié (même compte que la version web)
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _Mode mode = _Mode.login;
  final user = TextEditingController(), email = TextEditingController(), pass = TextEditingController();
  String msg = '';
  bool busy = false;

  SupabaseClient get sb => Supabase.instance.client;

  Future<void> _primary() async {
    setState(() => busy = true);
    try {
      switch (mode) {
        case _Mode.login:
          setState(() => msg = 'Connexion...');
          await sb.auth.signInWithPassword(email: email.text.trim(), password: pass.text);
          // La synchro se fait à l'ouverture de l'écran principal (AppStore.afterLogin)
        case _Mode.signup:
          if (user.text.trim().length < 2) {
            setState(() => msg = "Choisis un pseudo d'au moins 2 caractères.");
            break;
          }
          if (email.text.trim().isEmpty || pass.text.length < 6) {
            setState(() => msg = "Entre un email et un mot de passe d'au moins 6 caractères.");
            break;
          }
          setState(() => msg = 'Création du compte...');
          context.read<AppStore>().pendingOnboarding = true;
          final r = await sb.auth.signUp(email: email.text.trim(), password: pass.text, data: {'username': user.text.trim()});
          if (r.session != null) {
            // La synchro se fait à l'ouverture de l'écran principal (AppStore.afterLogin)
          } else {
            setState(() {
              msg = 'Compte créé. Connecte-toi maintenant.';
              mode = _Mode.login;
            });
          }
        case _Mode.reset:
          if (email.text.trim().isEmpty) {
            setState(() => msg = 'Entre ton email.');
            break;
          }
          setState(() => msg = 'Envoi...');
          await sb.auth.resetPasswordForEmail(email.text.trim(), redirectTo: passwordResetRedirect);
          setState(() => msg = "Si cet email existe, un lien vient d'être envoyé. Vérifie aussi tes spams.");
      }
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      setState(() => msg = (mode == _Mode.signup && m.contains('database')) ? 'Ce pseudo est déjà pris. Essaie-en un autre.' : 'Erreur : ${e.message}');
    } catch (e) {
      setState(() => msg = 'Erreur : $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final labels = {
      _Mode.login: ('Connexion à TOJI', 'Se connecter', 'Créer un compte'),
      _Mode.signup: ('Créer ton compte', 'Créer mon compte', "J'ai déjà un compte"),
      _Mode.reset: ('Mot de passe oublié', 'Envoyer le lien', 'Retour'),
    }[mode]!;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Glass(
              child: Column(children: [
                Text(labels.$1, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text('Tes séances sont sauvegardées dans ton compte et accessibles partout.', textAlign: TextAlign.center, style: TextStyle(color: c.sub, fontSize: 13)),
                const SizedBox(height: 12),
                if (mode == _Mode.signup) _field(user, "Ton pseudo (affiché dans l'app)"),
                _field(email, 'Email', type: TextInputType.emailAddress),
                if (mode != _Mode.reset) _field(pass, 'Mot de passe (6 caractères min.)', obscure: true),
                if (mode == _Mode.login)
                  TextButton(onPressed: () => setState(() => mode = _Mode.reset), child: const Text('Mot de passe oublié ?')),
                const SizedBox(height: 6),
                Text(msg, textAlign: TextAlign.center, style: TextStyle(color: c.sub, fontSize: 13)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: GhostButton(labels.$3, onPressed: busy ? null : () => setState(() => mode = mode == _Mode.login ? _Mode.signup : _Mode.login))),
                  const SizedBox(width: 10),
                  Expanded(child: PrimaryButton(labels.$2, onPressed: busy ? null : _primary)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctl, String hint, {bool obscure = false, TextInputType? type}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextField(controller: ctl, obscureText: obscure, keyboardType: type, decoration: InputDecoration(hintText: hint)),
      );
}
