import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/sharing.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import 'glass.dart';
import 'summary_sheet.dart';

/// Partager une séance (template) ou un résumé, par pseudo ou par lien
Future<void> showShareSheet(BuildContext context, {required String name, required Map<String, dynamic> template}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.toji.bg2,
    builder: (_) => ChangeNotifierProvider.value(value: context.read<SharingService>(), child: _ShareSheet(name: name, template: template)),
  );
}

class _ShareSheet extends StatefulWidget {
  final String name;
  final Map<String, dynamic> template;
  const _ShareSheet({required this.name, required this.template});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final pseudo = TextEditingController();
  String? token;
  bool revoked = false, busy = false;

  @override
  void dispose() {
    pseudo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.read<SharingService>();
    final c = context.toji;
    final sub = TextStyle(fontSize: 13, color: c.sub);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Partager « ${widget.name} »', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Text('Envoyer à un ami (pseudo exact)', style: sub),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: pseudo, decoration: const InputDecoration(hintText: 'Pseudo exact'))),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final msg = await svc.sendTo(pseudo.text, widget.template, widget.name);
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    showToast(context, msg);
                    if (msg.startsWith('Séance envoyée')) Navigator.pop(context);
                  },
            child: const Text('Envoyer'),
          ),
        ]),
        const SizedBox(height: 16),
        Text('Ou créer un lien', style: sub),
        const SizedBox(height: 6),
        if (token == null)
          GhostButton('Créer un lien de partage', onPressed: () async {
            final t = await svc.createLink(widget.template, widget.name);
            if (!context.mounted) return;
            t == null ? showToast(context, 'Impossible de créer le lien.') : setState(() => token = t);
          })
        else if (revoked)
          Text('Lien révoqué. Ceux qui ont déjà copié la séance la gardent.', style: sub)
        else ...[
          SelectableText(shareUrl(token!), style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          GhostButton('Copier le lien', onPressed: () {
            Clipboard.setData(ClipboardData(text: shareUrl(token!)));
            showToast(context, 'Lien copié.');
          }),
          const SizedBox(height: 8),
          GhostButton('Révoquer ce lien', danger: true, onPressed: () async {
            if (await svc.revokeLink(token!)) setState(() => revoked = true);
          }),
        ],
        const SizedBox(height: 12),
        GhostButton('Fermer', onPressed: () => Navigator.pop(context)),
      ]),
    );
  }
}

/// Ajoute une séance reçue à mes séances (copie)
void addSharedToProgram(AppStore store, SharedItem item) {
  final id = 't_${DateTime.now().millisecondsSinceEpoch}';
  final ex = ((item.template['ex'] as List?) ?? []).map((e) => Exercise.fromJson(Map<String, dynamic>.from(e))).toList();
  store.updateProgram((p) => p.templates[id] = DayTemplate(name: item.name, ex: ex));
}

/// Séances reçues + ouverture d'un lien de partage (affiché dans Réglages)
class ShareInbox extends StatefulWidget {
  const ShareInbox({super.key});
  @override
  State<ShareInbox> createState() => _ShareInboxState();
}

class _ShareInboxState extends State<ShareInbox> {
  final linkCtl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<SharingService>().loadInbox());
  }

  @override
  void dispose() {
    linkCtl.dispose();
    super.dispose();
  }

  Future<void> _openLink() async {
    final svc = context.read<SharingService>();
    final store = context.read<AppStore>();
    final token = tokenFromInput(linkCtl.text);
    if (token == null) return showToast(context, 'Colle un lien de partage TOJI.');
    final item = await svc.fromToken(token);
    if (!mounted) return;
    if (item == null) return showToast(context, "Ce lien n'existe plus.");
    linkCtl.clear();
    if (item.isSummary) {
      showSummary(context, item.summary, label: 'Résumé partagé par ${item.fromName}');
      return;
    }
    if (await confirmDialog(context, "${item.fromName} t'envoie la séance « ${item.name} ». L'ajouter à tes séances ?", yes: 'Ajouter')) {
      addSharedToProgram(store, item);
      if (mounted) showToast(context, 'Séance ajoutée à tes séances.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<SharingService>();
    final store = context.read<AppStore>();
    final c = context.toji;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (svc.inbox.isEmpty) Text('Aucune séance reçue.', style: TextStyle(color: c.sub, fontSize: 13)),
      for (final s in svc.inbox)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(border: Border.all(color: c.glassBorder), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('De ${s.fromName} · ${s.isSummary ? 'résumé de séance' : '${s.exerciseCount} exercice(s)'}', style: TextStyle(fontSize: 12, color: c.sub)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: PrimaryButton(s.isSummary ? 'Voir le résumé' : 'Accepter', onPressed: () async {
                  if (s.isSummary) {
                    await showSummary(context, s.summary, label: 'Résumé partagé par ${s.fromName}');
                  } else {
                    addSharedToProgram(store, s);
                  }
                  final err = await svc.respond(s.id, true);
                  if (context.mounted) showToast(context, err ?? (s.isSummary ? 'Résumé vu.' : 'Séance ajoutée à tes séances.'));
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GhostButton('Refuser', onPressed: () async {
                  final err = await svc.respond(s.id, false);
                  if (err != null && context.mounted) showToast(context, err);
                }),
              ),
            ]),
          ]),
        ),
      const SizedBox(height: 8),
      Text('Tu as reçu un lien ? Colle-le ici :', style: TextStyle(color: c.sub, fontSize: 13)),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: TextField(controller: linkCtl, decoration: const InputDecoration(hintText: 'https://…?share=…'))),
        const SizedBox(width: 8),
        FilledButton(onPressed: _openLink, child: const Text('Ouvrir')),
      ]),
    ]);
  }
}
