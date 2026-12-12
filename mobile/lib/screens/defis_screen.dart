import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/challenges.dart';
import '../data/sharing.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/share_sheet.dart';

const _libre = '__libre';

/// Défis entre amis
class DefisScreen extends StatefulWidget {
  const DefisScreen({super.key});
  @override
  State<DefisScreen> createState() => _DefisScreenState();
}

class _DefisScreenState extends State<DefisScreen> with WidgetsBindingObserver {
  final pseudo = TextEditingController(), title = TextEditingController(), exFree = TextEditingController();
  final desc = TextEditingController(), link = TextEditingController();
  String format = 'total';
  String? exo;
  String msg = '';
  bool sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<ChallengeService>().load());
  }

  // Retour dans l'app : on rafraîchit
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<ChallengeService>().load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in [pseudo, title, exFree, desc, link]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final svc = context.read<ChallengeService>();
    setState(() {
      sending = true;
      msg = 'Recherche de ton ami...';
    });
    final ex = exo == _libre ? exFree.text.trim() : (exo ?? '');
    final r = await svc.send(pseudo: pseudo.text.trim(), title: title.text.trim(), format: format, exName: ex, desc: desc.text.trim(), link: link.text.trim());
    if (!mounted) return;
    setState(() {
      sending = false;
      msg = r;
      if (r.startsWith('Défi envoyé')) {
        for (final c in [pseudo, title, exFree, desc, link]) {
          c.clear();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<ChallengeService>();
    final catalog = context.watch<AppStore>().catalog;
    final c = context.toji;
    exo ??= catalog.isEmpty ? _libre : catalog.first.n;
    final me = svc.me ?? '';
    List<Challenge> of(ChallengeSection s) => svc.list.where((x) => sectionOf(x, me) == s).toList();
    const gap = SizedBox(height: 8);

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([svc.load(), context.read<SharingService>().loadInbox()]);
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
        if (svc.error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(svc.error!, style: TextStyle(color: c.sub, fontSize: 13))),
        if (svc.list.isEmpty && svc.error == null && !svc.loading)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('Aucun défi pour le moment.', style: TextStyle(color: c.sub, fontSize: 13))),
        for (final (s, label) in const [
          (ChallengeSection.received, 'Défis reçus'),
          (ChallengeSection.active, 'En cours'),
          (ChallengeSection.sent, 'Envoyés'),
          (ChallengeSection.finished, 'Terminés'),
        ])
          if (of(s).isNotEmpty) ...[
            SectionTitle(label),
            for (final ch in of(s)) _ChallengeCard(ch: ch, key: ValueKey(ch.id)),
          ],
        const SizedBox(height: 14),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Séances partagées avec moi', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            const ShareInbox(),
          ]),
        ),
        const SizedBox(height: 14),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Envoyer un défi', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            TextField(controller: pseudo, decoration: const InputDecoration(hintText: 'Pseudo exact de ton ami')),
            gap,
            TextField(controller: title, decoration: const InputDecoration(hintText: 'Titre du défi (ex. Tour Mike Tyson)')),
            gap,
            DropdownButtonFormField<String>(
              value: format,
              isExpanded: true,
              items: [for (final e in formatOptions.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => format = v ?? format),
            ),
            gap,
            DropdownButtonFormField<String>(
              value: exo,
              isExpanded: true,
              items: [
                for (final e in catalog.map((x) => x.n).toSet()) DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)),
                const DropdownMenuItem(value: _libre, child: Text('Exercice libre (écrit moi-même)')),
              ],
              onChanged: (v) => setState(() => exo = v),
            ),
            if (exo == _libre) ...[gap, TextField(controller: exFree, decoration: const InputDecoration(hintText: "Nom de l'exercice libre"))],
            gap,
            TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(hintText: 'Description des gestes (ce que ton ami doit faire)')),
            gap,
            TextField(controller: link, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'Lien de référence (facultatif, https://...)')),
            if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: TextStyle(color: c.sub, fontSize: 13))),
            const SizedBox(height: 10),
            PrimaryButton('Envoyer le défi', onPressed: sending ? null : _send),
          ]),
        ),
      ]),
    );
  }
}

class _ChallengeCard extends StatefulWidget {
  final Challenge ch;
  const _ChallengeCard({super.key, required this.ch});
  @override
  State<_ChallengeCard> createState() => _ChallengeCardState();
}

class _ChallengeCardState extends State<_ChallengeCard> {
  final score = TextEditingController();

  @override
  void dispose() {
    score.dispose();
    super.dispose();
  }

  void _err(String? e) {
    if (e != null && mounted) showToast(context, e);
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.read<ChallengeService>();
    final c = context.toji;
    final ch = widget.ch;
    final me = svc.me ?? '';
    final isSender = ch.fromUser == me;
    final other = svc.nameOf(isSender ? ch.toUser : ch.fromUser);
    final myScore = isSender ? ch.fromScore : ch.toScore;
    final otherScore = isSender ? ch.toScore : ch.fromScore;
    final sub = TextStyle(color: c.sub, fontSize: 13);

    final body = <Widget>[];
    if (ch.status == 'pending') {
      body.add(isSender
          ? Text('En attente de la réponse de $other.', style: sub)
          : Row(children: [
              Expanded(child: PrimaryButton('Accepter', onPressed: () async => _err(await svc.respond(ch.id, true)))),
              const SizedBox(width: 8),
              Expanded(child: GhostButton('Refuser', onPressed: () async => _err(await svc.respond(ch.id, false)))),
            ]));
    } else if (ch.status == 'refused') {
      body.add(Text('Défi refusé.', style: sub));
    } else if (ch.status == 'expired' || (ch.status == 'accepted' && ch.isLate)) {
      body.add(const Text('Délai dépassé, le défi est annulé.', style: TextStyle(color: TojiColors.danger, fontSize: 13)));
    } else if (ch.status == 'accepted') {
      body.add(myScore == null
          ? Row(children: [
              Expanded(child: TextField(controller: score, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Ton score'))),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () async {
                  final v = int.tryParse(score.text);
                  if (v == null) return showToast(context, 'Entre ton score.');
                  _err(await svc.submitScore(ch.id, v));
                },
                child: const Text('Valider'),
              ),
            ])
          : Text('Ton score : $myScore. En attente du score de $other.', style: sub));
    } else if (ch.status == 'done') {
      body.addAll([
        Text.rich(TextSpan(children: [
          TextSpan(text: 'Toi : $myScore', style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: ' · $other : $otherScore'),
        ])),
        const SizedBox(height: 4),
        Text(resultText(ch, me, other), style: TextStyle(color: c.accent1, fontSize: 13)),
      ]);
    }
    if (ch.deletable) {
      body.addAll([
        const SizedBox(height: 10),
        GhostButton('Supprimer', onPressed: () async {
          if (await confirmDialog(context, 'Supprimer ce défi ?', yes: 'Supprimer')) _err(await svc.delete(ch.id));
        }),
      ]);
    }

    return Glass(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ch.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 2),
        Text('${formatLabels[ch.format] ?? ch.format} · ${isSender ? 'Envoyé à $other' : 'De $other'}', style: TextStyle(color: c.sub, fontSize: 12)),
        const SizedBox(height: 6),
        Text.rich(TextSpan(children: [
          TextSpan(text: ch.exName, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (ch.exDesc.isNotEmpty) TextSpan(text: ' — ${ch.exDesc}'),
        ]), style: const TextStyle(fontSize: 13)),
        if (ch.link != null && ch.link!.startsWith('https://'))
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
            onPressed: () => launchUrl(Uri.parse(ch.link!), mode: LaunchMode.externalApplication),
            child: const Text('Voir la référence'),
          ),
        const SizedBox(height: 8),
        ...body,
      ]),
    );
  }
}
