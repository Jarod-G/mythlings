# Epics et user stories

Le backlog de référence. La commande `/plan-backlog` le transforme en issues GitHub. Les critères d'acceptation détaillés de chaque story sont rédigés à ce moment-là à partir de `docs/GDD.md`.

**Équilibre visé :** autant de points pour chaque agent, milestone par milestone. Les stories `any` servent d'ajustement : elles vont à celui qui n'a plus rien de prêt.

| Milestone | Jarod (pts) | Quentin (pts) | any (pts) |
| --- | --- | --- | --- |
| M1 Prototype | 32 | 25 | 2 |
| M2 MVP solo | 38 | 37 | 7 |
| M3 En ligne | 22 | 19 | 3 |
| M4 Test fermé | 3 | 5 | 2 |
| **Total** | **95** | **86** | **14** |

## Epics

| Epic | Contenu | Domaine principal |
| --- | --- | --- |
| E1 | Moteur de combat | Jarod |
| E2 | Affichage du combat et placement | Quentin |
| E3 | Contenu et données (monstres, textes) | Jarod |
| E4 | Progression, économie, sauvegarde | Jarod + Quentin |
| E5 | Modes solo : campagne, Puits, quotidien | Jarod (logique) + Quentin (écrans) |
| E6 | En ligne : Supabase, classements, Écho, Titan | Quentin (réseau) + Jarod (règles) |
| E7 | Interface et navigation | Quentin |
| E8 | Assets, effets, audio | Quentin |
| E9 | Équilibrage, outillage, publication | Jarod + Quentin |

## Contrats (à faire en premier dans chaque milestone)

| ID | Contrat | Propriétaire | Taille | Milestone | Contenu minimal |
| --- | --- | --- | --- | --- | --- |
| C1 | Entrée et journal de combat | jarod | 2 | M1 | Entrée : équipe de 5, placement sur la grille 2×3, ordres pré-combat par monstre. Journal : liste ordonnée d'événements horodatés (temps simulé) : `spawn`, `action`, `damage`, `heal`, `shield`, `status`, `energy`, `ultimate`, `death`, `end`. Chaque événement : acteur, cible(s), valeurs, case de grille. |
| C2 | Données monstres et nommage des assets | jarod | 1 | M1 | Colonnes de `monsters.csv` et `skills.csv`, identifiants, et nommage `assets/sprites/monster_<id>_<anim>.png`. |
| C3 | État du joueur (PlayerState) et sauvegarde | jarod | 2 | M2 | Structure de l'état (collection, niveaux, monnaies, compteurs de capture, quotidiennes), versionnage, API de lecture pour l'UI. |
| C4 | API scores et classements | quentin | 2 | M3 | Payload envoyé à `submit_score`, réponses, lecture du top 100 et de « mon rang », règles de cache. |

## M1 Prototype

| ID | Story | Agent | Taille | Dépend de |
| --- | --- | --- | --- | --- |
| E1-1 | Modèle de monstre chargé depuis `monsters.csv` | jarod | 3 | C2 |
| E1-2 | Grille 2×3 et règles de ciblage (mêlée, ligne arrière protégée, formes de zone) | jarod | 5 | E1-1 |
| E1-3 | Boucle de combat déterministe (vitesse, jauge, énergie, ultime, limite 60 s) qui produit le journal | jarod | 5 | C1, E1-2 |
| E1-4 | Table des types (deux triangles, Lumière/Brume) et multiplicateurs | any | 2 | E1-1 |
| E1-5 | Ordres pré-combat (priorité de cible, timing d'ultime) côté core | jarod | 3 | E1-3 |
| E1-6 | Moteur d'effets piloté par les données (dégâts, soin, bouclier, étourdir, provocation, vol d'énergie) | jarod | 8 | E1-3 |
| E1-7 | Synergies de lignées (bonus à 2 et à 4) | jarod | 3 | E1-3 |
| E3-1 | 6 monstres de prototype dans les CSV, au budget de puissance | jarod | 2 | E1-6 |
| E2-1 | Scène de combat qui rejoue le journal (x1, x2, x4, résultat direct) | quentin | 5 | C1 |
| E2-2 | Écran de placement : drag au-dessus du doigt, aimantation, tap-tap, annuler, cibles ≥ 48 dp | quentin | 5 | C2 |
| E2-3 | Placeholders visuels : forme colorée + icône d'élément, barres de PV et d'énergie | quentin | 2 | C2 |
| E2-4 | Écran de résultat + bouton rejouer | quentin | 2 | E2-1 |
| E2-5 | UI des ordres pré-combat | quentin | 2 | C1 |
| E7-1 | Enchaînement minimal : accueil → placement → combat → résultat | quentin | 3 | E2-4 |
| E8-1 | Charte visuelle : palette Lospec, police pixel libre, thème Godot à partir d'un pack UI Kenney | quentin | 3 | — |
| E9-1 | Simulateur headless de masse (N combats, export CSV) | quentin | 3 | E1-3 |

## M2 MVP solo

| ID | Story | Agent | Taille | Dépend de |
| --- | --- | --- | --- | --- |
| E4-2 | XP, niveaux, Rang de Conteur, plafond de niveau | jarod | 3 | C3 |
| E4-3 | Capture par drop, Fil du destin, doublons → fragments | jarod | 3 | C3, E1-3 |
| E4-4 | Éveil (étoiles) et reliques forgées | jarod | 5 | E4-2 |
| E4-5 | Monnaies et `economy.csv` | jarod | 2 | C3 |
| E4-7 | Talents (3 paliers, 1 choix parmi 3) | jarod | 3 | C3 |
| E3-2 | Les 24 monstres du MVP (stats + kits) dans les CSV | jarod | 5 | E1-6 |
| E5-1 | Campagne : 2 régions × 20 niveaux (données), étoiles, balayage limité à 30/jour | jarod | 5 | E4-3 |
| E5-3 | Puits : étages 1 à 50 conçus à la main + Gardiens | jarod | 5 | E3-2 |
| E9-2 | Rapport d'équilibrage (taux de victoire, impact, monstres hors norme) | jarod | 3 | E9-1, E3-2 |
| E9-3 | Simulateur d'économie (3 profils de joueur, temps jusqu'au plafond) | jarod | 2 | E4-5 |
| E4-1 | Sauvegarde locale chiffrée et versionnée | quentin | 3 | C3 |
| E4-6 | Expéditions et gains hors-ligne (heure locale en M2, heure serveur en M3) | quentin | 3 | C3 |
| E5-2 | Écran carte de campagne | quentin | 3 | E5-1 |
| E5-4 | Écran du Puits (chemin vertical continu) | quentin | 3 | E5-3 |
| E5-6 | Écran des quotidiennes et du calendrier | quentin | 2 | E5-5 |
| E7-2 | Barre de navigation 5 onglets + accueil en cartes | quentin | 3 | E7-1 |
| E7-3 | Grimoire : grille, silhouettes, fiche monstre, Fil du destin visible | quentin | 5 | C3 |
| E7-4 | Écran monstre : niveau, éveil, reliques, talents | quentin | 5 | E4-4, E4-7 |
| E8-2 | Pipeline d'import des sprites vers SpriteFrames | quentin | 2 | C2 |
| E8-3 | Shaders : flash au coup, dissolution au KO, lueur de synergie, palette des Creux | quentin | 3 | E2-1 |
| E8-4 | Intégration des sprites des 24 monstres (génération PixelLab faite par un humain) | quentin | 5 | E8-2 |
| E3-3 | Textes du Grimoire et descriptions des 24 monstres | any | 2 | E3-2 |
| E5-5 | Quêtes quotidiennes et calendrier 28 jours (logique) | any | 3 | C3 |
| E3-5 | Liens cachés (paires adjacentes, bonus + lore) | any | 2 | E1-7 |

## M3 En ligne

| ID | Story | Agent | Taille | Dépend de |
| --- | --- | --- | --- | --- |
| E6-6 | Écho du jour : boss, élément du jour, 3 essais, score | jarod | 3 | C4 |
| E6-7 | Titan : 3 phases, 8 affixes, essais cumulables, meilleur essai, mode Équilibré | jarod | 8 | C4 |
| E6-8 | Usure des légendes, départage, prime de première fois | jarod | 3 | E6-7 |
| E6-9 | Rattrapage : plafond hebdo, Vent des Anciens, coûts réduits | jarod | 3 | E6-4 |
| E9-4 | Recherche génétique de la compo dominante par boss et affixe | jarod | 5 | E6-7, E9-1 |
| E6-1 | Auth anonyme et profil joueur | quentin | 3 | C4 |
| E6-2 | Edge Function `submit_score` + vérification de vraisemblance + limite d'envois | quentin | 5 | C4 |
| E6-3 | Écran classements : top 100, mon rang, cache 5 min | quentin | 3 | C4 |
| E6-4 | Heure serveur et `config` (plafond, rang de référence) branchées dans le jeu | quentin | 2 | E6-1 |
| E6-5 | Tâche hebdo GitHub Actions : rotation Titan/affixe, purge, projet maintenu actif | quentin | 2 | C4 |
| E9-5 | Télémétrie : taux d'utilisation des monstres dans le top 100 | quentin | 2 | E6-3 |
| E6-10 | Écran Boss (Écho et Titan) | any | 3 | E6-6 |

## M4 Test fermé

| ID | Story | Agent | Taille | Dépend de |
| --- | --- | --- | --- | --- |
| E9-8 | Patch d'équilibrage n°1 à partir de la télémétrie | jarod | 3 | E9-5 |
| E9-6 | Fiche Play Store, icône, captures d'écran | quentin | 2 | — |
| E9-7 | Export release signé + mise en test fermé | quentin | 3 | E9-6 |
| E3-4 | Dialogues d'histoire des chapitres 1 et 2 | any | 2 | E3-2 |
