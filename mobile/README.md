# TOJI en Flutter

Réécriture de l'app web TOJI (HTML/JS) en Flutter (Dart), pour Android et iOS.
Elle utilise **le même projet Supabase** que la version web : mêmes comptes, mêmes tables
(`sessions`, `settings`), mêmes formats de données. On peut donc utiliser les deux versions en même temps.

## Lancer l'app

1. Installer Flutter : https://docs.flutter.dev/get-started/install
2. Dans ce dossier :
   ```
   flutter pub get
   flutter run            # sur un téléphone branché ou un émulateur
   flutter build apk      # pour générer l'APK Android
   ```
3. Tests : `flutter test`

## Organisation du code (`lib/`)

| Fichier | Rôle (équivalent dans index.html) |
|---|---|
| `main.dart` | Démarrage, Supabase, thème, barre de navigation (NAVS, showView) |
| `config.dart` | URL et clé Supabase (SUPA_URL, SUPA_KEY) |
| `models.dart` | Séance, exercice, programme, réglages (formats JSON identiques au web) |
| `theme.dart` | Palettes et couleurs, thème clair/sombre (PALETTES, applyTheme) |
| `data/defaults.dart` | Programme par défaut, jours, familles d'objectifs (DEFAULT_TEMPLATES, FAMILIES) |
| `data/catalog.dart` | Catalogue de 51 exercices et fiches techniques (BASE_CATALOG, EXERCISE_GUIDES) |
| `data/store.dart` | Stockage local + synchro Supabase (loadSessions, pushSessions, pullFromCloud, afterLogin) |
| `data/active_session.dart` | Séance en cours, sauvegardée en continu (saveActiveSession, finishSession) |
| `logic/stats.dart` | Série, statut des jours, résumé de fin de séance, objectifs (computeStreakInfo, buildSummary) |
| `screens/` | Connexion, Questionnaire, Accueil, Séance (+ Catalogue), Séance hors programme, Suivi (Rapport, Historique, Objectifs), Programme, Défis, Réglages |
| `data/reminders.dart` | Rappels de séance (notifications locales) |
| `widgets/backup.dart` | Export / import, photo de fond |
| `widgets/` | Carte « verre », minuteur, résumé de séance, fiche technique |

## Déjà porté (étape 1)

- Connexion, création de compte, mot de passe oublié
- Synchro avec le compte (séances, réglages, programme, exercices perso) et protection entre comptes
- Accueil : séance du jour, jour sauté (voyage), rattrapage d'une séance passée, stats, semaine de série, objectif du mois
- Séance : saisie des séries, OK + minuteur de repos, minuteur de gainage, fiche technique, sauvegarde en continu, anti-doublon, résumé de fin (anneau, reps, records, comparaison)
- Historique : liste, résumé d'une séance passée, suppression
- Réglages : nom de l'app, thème clair/sombre, 8 palettes, temps de repos, resynchro, déconnexion

## Étape 2 : catalogue

- Sous-onglets Séance / Catalogue dans l'onglet Séance
- Catalogue : filtres par zone et matériel, séance composée (6 exercices, 3 zones, 2 par zone) avec les mêmes règles que le web
- Exercices perso : ajout (répétitions ou chrono) et suppression, synchronisés avec le compte
- Séance hors programme : doit toucher les zones de la séance prévue, aussi proposée au rattrapage d'un jour passé

## Étape 3 : suivi

- Onglet Suivi avec sous-onglets Rapport / Historique / Objectifs (le dernier ouvert est retenu)
- Rapport semaine ou mois : séances faites, manquées, total d'un exercice ou d'une famille au choix, meilleure série comparée à la période précédente
- Objectifs du mois : 3 barres, réglage de l'exercice, du nombre et de la couleur, choix de l'objectif affiché à l'accueil
- Calendrier de série (depuis l'accueil ou le Suivi) avec légende et bilan du mois

## Étape 4 : programme

- Réglages → Mon programme : séance de chaque jour de la semaine
- Contenu d'une séance : ajout (depuis le catalogue ou nom libre), modification, suppression, réordonnancement par glisser, fiche technique, note perso
- Création, renommage et suppression de séances (les jours concernés passent en repos)
- Modèle prêt à l'emploi « Mon programme 4 jours »
- Chaque changement est enregistré sur le téléphone et dans le compte (le programme est toujours envoyé avec les réglages pour ne jamais être effacé)

## Étape 5 : défis entre amis

- Envoi d'un défi par pseudo exact (4 formats, exercice du catalogue ou libre, description, lien https)
- Défis reçus, en cours, envoyés et terminés : accepter, refuser, saisir son score, résultat, suppression
- Passage automatique en « expiré » après le délai, mise à jour en temps réel (Supabase Realtime), tirer pour rafraîchir
- Le destinataire est prévenu par la fonction serveur `notify-challenge` (pour l'instant, la notification arrive sur la version web installée ; la notification sur téléphone viendra à l'étape Notifications)

## Étape 6 : partage de séances

- Partager une séance du programme (Mon programme → Partager cette séance) ou le résumé d'une séance terminée
- Par pseudo exact, ou par lien (copie et révocation du lien) ; le lien est celui de la version web, il marche partout
- Réglages → Séances reçues : accepter (copie dans mes séances), voir un résumé reçu, refuser, ou coller un lien reçu

## Corrections faites en route

- Synchro : les séances du téléphone pas encore envoyées (hors connexion) ne sont plus écrasées par la version du compte
- Suppression hors connexion : la séance supprimée ne revient plus à la synchro suivante (suppression mise en attente)
- Le programme est toujours envoyé avec les réglages (sur le web, changer un réglage pouvait effacer le programme du compte)
- Nouvelle séance : les cases ne gardent plus les chiffres de la séance précédente
- Retour dans l'app : l'accueil se met à jour (changement de jour) et la synchro repart
- Déconnexion : la séance en cours et les suppressions en attente sont effacées du téléphone

## Étape 7 : finitions

- **Première connexion** : après la création d'un compte, questionnaire (modèle, jours, objectif, niveau, exercices) qui construit un programme A/B. Il peut être refait dans Mon programme.
- **Rappels de séance** : notifications locales programmées chaque semaine (heure réglable par jour, phrase de motivation, même app fermée, reprogrammées après redémarrage du téléphone). Bandeau sur l'accueil quand l'heure est passée et la séance pas faite.
- **Illustrations** des exercices dans les fiches techniques (SVG repris du web, aux couleurs du thème)
- **Sauvegarde** : export en fichier JSON via le menu de partage, import d'une sauvegarde (web ou app, sans doublons), réinitialisation de l'historique
- **Photo de fond** choisie dans la galerie
- **Rattrapage par texte** (« Pompes: 15,12,10 »)

## Améliorations ajoutées (en plus de la version web)

- Flamme de série toujours visible en haut, avec le nombre de jours ; elle ouvre le calendrier
- L'export contient aussi le programme et les exercices perso, et l'import les reprend
- Réinitialiser l'historique efface aussi les séances du compte (sur le web, elles revenaient à la synchro suivante)
- Renommer et supprimer une séance du programme, abandonner une séance en cours

## Étape 8 : matériel, poids et illustrations

- À l'inscription (et dans Réglages) : lieu (maison / salle) et matériel (haltères, barre avec disques, barre de traction, élastique ; poids du corps toujours compris). Les comptes existants voient un bandeau sur l'accueil pour le renseigner.
- Catalogue, séance hors programme et questionnaire ne proposent que les exercices faisables avec ce matériel (filtre « Mon matériel », modifiable). 9 exercices ajoutés (squat barre, soulevé de terre, tractions supination…).
- Exercices avec charge (haltères, barre, machine, sac à dos, ou case « Avec charge » dans Mon programme) : case kg par série, préremplie avec le poids de la dernière fois.
- Calculs : volume soulevé (kg × reps), force estimée (formule d'Epley) pour les records et la progression du rapport. Monter le poids avec moins de reps compte comme un progrès.
- Les poids sont enregistrés dans un champ à part (`weights`) : la version web continue de lire les séances sans problème.
- Fiche technique + schéma pour les 60 exercices du catalogue (aperçu : `apercu_illustrations.png`).

## Ce qui reste hors de l'app

- **Notification push des défis sur téléphone** : il faut un projet Firebase (Firebase Cloud Messaging) relié à l'app, puis adapter la fonction serveur `notify-challenge` pour qu'elle envoie aussi vers les téléphones. En attendant, la liste des défis se met à jour en temps réel quand l'app est ouverte.
- **Icône de l'app** : fournir une image carrée 1024×1024, puis utiliser le paquet `flutter_launcher_icons`.
- **Ouvrir un lien de partage directement dans l'app** (liens profonds) : demande un domaine configuré ; pour l'instant on colle le lien dans Réglages → Séances reçues.

## Configuration Android déjà faite

`android/app/build.gradle` (desugaring pour les rappels) et `AndroidManifest.xml` (internet, notifications, redémarrage, liens https). Sur iOS, la description d'accès aux photos est dans `Info.plist`.
