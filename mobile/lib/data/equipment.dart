import '../models.dart';

/// Lieu et matériel de la personne (réglages « place » et « equipment »)
const places = {'maison': 'À la maison', 'salle': 'En salle'};

/// Matériel qu'on peut avoir à la maison (le poids du corps est toujours là)
const homeEquipment = {
  'halteres': 'Haltères',
  'barre': 'Barre avec disques',
  'traction': 'Barre de traction',
  'elastique': 'Élastique',
};

/// Matériel du catalogue → clé de matériel nécessaire (null = toujours possible)
const _need = {
  'Poids du corps': null,
  'Sac à dos': null, // charge improvisée : sac, bouteilles…
  'Haltères': 'halteres',
  'Barre': 'barre',
  'Barre de traction': 'traction',
  'Élastique': 'elastique',
  'Machine': 'salle',
};

/// Matériel avec lequel on travaille une charge (on note les kg)
const loadedEquip = {'Haltères', 'Barre', 'Machine', 'Sac à dos'};

class Equipment {
  final String place;
  final Set<String> items;
  const Equipment(this.place, this.items);

  factory Equipment.of(AppSettings s) => Equipment(
        s.raw['place'] as String? ?? 'maison',
        {...((s.raw['equipment'] as List?) ?? const []).cast<String>()},
      );

  /// Vrai si la personne n'a encore rien indiqué (comptes créés avant cette option)
  static bool unset(AppSettings s) => s.raw['place'] == null;

  bool has(String key) => place == 'salle' || items.contains(key);

  bool canDo(CatalogExercise e) {
    if (!_need.containsKey(e.equip)) return true; // matériel perso inconnu : on le montre
    final k = _need[e.equip];
    return k == null || has(k);
  }

  String get label {
    if (place == 'salle') return 'En salle (tout le matériel)';
    final names = items.map((k) => homeEquipment[k]).whereType<String>().toList();
    return names.isEmpty ? 'À la maison, poids du corps' : 'À la maison : poids du corps, ${names.join(', ').toLowerCase()}';
  }
}

/// Un exercice se fait-il avec une charge (kg) ?
bool isLoaded(Exercise ex, List<CatalogExercise> catalog) {
  if (ex.weighted) return true;
  final c = catalog.where((x) => x.n == ex.n).firstOrNull;
  return c != null && loadedEquip.contains(c.equip);
}
