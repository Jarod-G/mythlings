# Mythlings — Game Design (spec pour les agents)

> Version de travail du GDD, condensée pour les agents. Le GDD complet et à jour, avec ses schémas, est ici : https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX
> En cas de contradiction, c'est le GDD complet qui fait foi. Une question ouverte = label `question:humain` sur une issue, pas de décision prise seul.

## 1. Piliers

- Aucune puissance ne s'achète. Pas de monétisation en V1 (cosmétiques au maximum, plus tard).
- En end game, le savoir bat les stats : les modes classés « Équilibré » normalisent les stats.
- Rattrapable en 3 à 4 mois de jeu régulier, pas en une semaine.
- Pas d'énergie bloquante, pas de streak punitive, pas de pop-up d'achat.
- Sessions de 5 à 15 min, portrait, à une main, hors-ligne sauf envoi des scores.
- Zéro coût serveur : tout tourne sur le téléphone, Supabase gratuit ne stocke que profils, scores et snapshots.

## 2. Boucle et modes

Farmer (zones, expéditions) → Récolter (captures, fragments, essences) → Monter (niveau, éveil, reliques) → Se tester (Puits, Écho, Titan) → les paliers débloquent la suite.

| Mode | Session | Fréquence | Rapporte |
| --- | --- | --- | --- |
| Expéditions (hors-ligne) | 10 s | À chaque ouverture, 8 h max | XP, or, essences ; utilise les monstres du banc |
| Campagne (farm) | 1 à 3 min | À volonté | Captures des monstres de la zone, fragments, reliques |
| Quêtes quotidiennes | ~10 min | 1/jour | Écailles, éclats d'éveil |
| Écho du jour (boss quotidien) | 1 à 2 min | 3 essais/jour | Essences de l'élément du jour, classement du jour |
| Titan de la semaine (boss hebdo) | ~2 min | 3 essais/jour, cumulables jusqu'à 6 | Classement, reliques uniques, titres |
| Puits de l'Oubli (tour infinie) | 1 à 3 min/étage | À volonté | Paliers tous les 10 étages, classement |

Déblocages : campagne et expéditions dès le début ; quêtes au Rang de Conteur 3 ; Puits au rang 5 ; Écho au rang 10 ; Titan après le chapitre 1 ; modes Équilibrés et Puits de saison après le chapitre 3.

### Campagne
- 6 régions × 20 niveaux ; chaque niveau a sa liste de monstres capturables.
- Balayage (résultat direct) d'un niveau à 3 étoiles, limité à 30 par jour.

### Quotidien
- 5 quêtes tirées d'un pool qui pousse à varier (« gagne 3 combats avec un Sylve »).
- Écho du jour : l'élément change chaque jour.
- Calendrier de connexion sur 28 jours, n'avance que quand on se connecte, ne se remet jamais à zéro.

### Titan de la semaine
- 6 Titans en rotation, un affixe de Brume par semaine (pool d'au moins 8 affixes).
- 3 phases (à 66 % et 33 % des PV).
- Score retenu = meilleur essai de la semaine (pas la somme).
- Deux classements : Libre et Équilibré (stats normalisées).
- Récompenses : paliers de dégâts garantis + percentiles (top 1, 5, 10, 25, 50 %).

### Puits de l'Oubli
- Étages 1 à 100 conçus à la main (énigmes de placement), puis générés depuis une graine commune.
- Gardien + récompense tous les 10 étages.
- Classement : étage atteint, puis puissance d'équipe la plus faible.
- Puits de saison mensuel : modificateurs, stats équilibrées, classement remis à zéro.

### Top 100 qui tourne
1. Récompenses de prestige (titre, cadre, aura). Ressources ≤ palier top 1 % + 20 %. Jamais de monstre ou relique exclusifs.
2. Usure des légendes : les 5 monstres de l'équipe classée top 100 sont « épuisés » pour le Titan suivant (même règle d'un mois sur l'autre pour le Puits de saison). Question ouverte : 5 monstres ou seulement les 2 plus gros dégâts.
3. Équipes et replays du top 100 publiés au reset, pas pendant la semaine.
4. Combinaison Titan + affixe rare (48 combinaisons minimum).
5. Première entrée dans le top 100 : Éclats de Brume ×2.
6. Départage : puissance d'équipe la plus faible, puis le moins d'essais.

## 3. Univers

Les Mythlings sont de petits esprits nés des histoires humaines. Oubliés, ils deviennent des Creux (versions sombres, corrompues par la Brume Creuse). Le joueur est un Conteur qui les consigne dans son Grimoire. Mignon en surface, mélancolique en dessous. Dialogues légers, entrées du Grimoire sombres et poétiques.

| Région | Élément | Inspiration |
| --- | --- | --- |
| Les Dunes d'Ambre | Flamme | Mythes solaires égyptiens |
| L'Archipel Profond | Marée | Mythes grecs de la mer |
| La Forêt des Mille Lanternes | Sylve | Folklore japonais (yōkai) |
| Les Forges de Granit | Roche | Mythes nordiques |
| Les Pics Hurlants | Orage | Mythes slaves |
| La Toundra Muette | Givre | Mythes du Grand Nord |

6 chapitres, chacun conclu par le Titan de la région. Twist : la Brume est un Mythling, Léthé, le mythe de l'oubli. Le Puits est une descente dans la Brume. Les Échos sont des fragments de Titans.

## 4. Monstres

Chaque monstre : Élément + Lignée + Rôle + passif + ultime. Équipe de 5. La rareté ne change que la difficulté d'obtention : même budget de puissance au niveau max.

### Éléments
- Triangle primal : Flamme > Sylve > Marée > Flamme.
- Triangle céleste : Roche > Orage > Givre > Roche.
- Lumière et Brume se battent mutuellement, neutres face au reste. Les Creux sont de Brume.
- Avantage +25 % de dégâts infligés, désavantage −20 %, neutre entre les triangles.

### Lignées (bonus à 2 et à 4)
| Lignée | Bonus à 2 | Bonus à 4 |
| --- | --- | --- |
| Bêtes Totems | +8 % d'attaque par Bête vivante | Les Bêtes frappent la même cible ensemble |
| Colosses | Bouclier de 15 % des PV au début | Bouclier rechargé à mi-combat |
| Esprits Errants | Premier coup reçu annulé | Esquive aussi le premier contrôle |
| Sylphes | Soins +20 % | Soins en trop → boucliers |
| Dracs | +30 énergie au départ | Ultime suivant −25 % de coût |
| Creux | Vol de vie 10 % | Chaque Creux affaiblit les soins ennemis |

### Rôles
Gardien (avant, encaisse, provoque) · Lame (avant, mêlée) · Arcaniste (arrière, distance, zones ligne/colonne/croix) · Soutien (arrière, soins, boucliers) · Entraveur (arrière, étourdit, ralentit, vole de l'énergie) · Traqueur (saute sur la ligne arrière).

### Liens cachés
Paires d'un même mythe adjacentes sur la grille : petit bonus + lore commun. Non listés en jeu.

### Contenu
MVP 24 monstres (4 par élément) ; lancement 36 + versions Creux ; puis 4 à 6 par mois.

## 5. Combat (auto-battle + placement)

- Déterministe : même entrée → même résultat. Pas de critique ni d'esquive aléatoires. La seed ne sert qu'à départager les égalités exactes.
- Grille 2 rangées × 3 colonnes par camp, 5 monstres, une case vide.
- Mêlée : frappe l'ennemi avant de la même colonne, sinon le plus proche. La rangée arrière est protégée tant que quelqu'un tient devant (sauf Traqueurs et certaines zones).
- Formes de zone : ligne, colonne, croix, adjacent.
- Vitesse → jauge d'action. Attaque de base +25 énergie, coup reçu +10. À 100, ultime automatique.
- Durée max 60 s simulées : défaite (tour) ou fin du score (boss).
- Lecture x1, x2, x4, bouton « résultat direct » pour un combat déjà gagné.
- Ordres pré-combat par monstre : priorité de cible (plus proche, plus faible, ligne arrière, Soutien ennemi) et timing d'ultime (dès que possible, ou déclencheur : boss < 50 %, allié < 30 %).
- Le core produit un **journal de combat** (liste d'événements) ; l'affichage ne fait que le rejouer.

## 6. Progression et économie

| Source | Plage | Comment | Plafond |
| --- | --- | --- | --- |
| Niveau | 1 à 60 | XP + or | Rang de Conteur et plafond hebdo |
| Éveil | 0 à 5 étoiles | Fragments du monstre | 5 étoiles |
| Reliques | 2 emplacements, +0 à +10 | Forgées, stats choisies (pas de hasard) | +10 |
| Talents | 3 paliers | 1 choix parmi 3 (alternatives, pas bonus) | — |

| Monnaie | Source | Usage |
| --- | --- | --- |
| Or | Partout | Niveaux, forge |
| Essences (une par élément) | Écho, expéditions | Éveil, talents |
| Fragments (par monstre) | Tous les combats, doublons | XP et éveil (pas la capture) |
| Écailles | Quêtes, Titan | Boutique de rattrapage |
| Éclats de Brume | Titan, Puits | Reliques uniques, Creux |

### Capture
| Rareté | Chance par victoire | Moyenne | Garanti à |
| --- | --- | --- | --- |
| Commun | 10 % | 10 combats | 30 |
| Rare | 4 % | 25 | 75 |
| Épique | 1,5 % | ~67 | 200 |
| Légendaire | 0,5 % | 200 | 600 |

- Légendaires uniquement aux niveaux Gardiens et étages Gardiens du Puits.
- Fil du destin : compteur visible par monstre, capture garantie à 3× la moyenne.
- Doublon → fragments du monstre. Le Vent des Anciens n'augmente pas les captures.

### Rendement dégressif (question ouverte)
Après ~90 min de farm par jour : gains à 50 %, puis 25 % après 3 h, jamais 0. Les quotidiennes ne sont jamais réduites.

### Rattrapage
1. Plafond de niveau 30 au lancement, +2 par semaine jusqu'à 60.
2. Vent des Anciens (XP et or) selon l'écart au rang de référence (médiane des actifs) : >20 rangs ×2,5 ; 10–20 ×1,75 ; 5–10 ×1,25 ; <5 rien.
3. Niveaux 20 rangs ou plus sous le plafond : −30 % de coût.
4. Monstres d'event capturables ensuite dans une zone permanente.
5. Modes Équilibrés dès le chapitre 3.

Cibles : ~95 % de la puissance max en ~3 mois (1 h 30/jour), 4–5 mois (45 min/jour), 7–8 mois (20 min/jour).

## 7. Équilibrage

```
Budget = PV/10 + ATK + 1,5 × DEF + 2 × VIT + Valeur du kit = 1000 ± 3 %
XP(n) = 100 × 1,12^n
```

- Données dans `data/*.csv`, jamais en dur.
- Simulateur headless : taux de victoire, impact (avec/sans), dégâts aux boss. Hors de [45 %, 55 %] → à revoir.
- Recherche génétique de compo dominante par boss/affixe.
- Télémétrie : alerte si un monstre est dans > 40 % du top 100 Équilibré.
- Patch mensuel, plus de buffs que de nerfs, remboursement total 2 semaines après une modif.
- Toute stratégie a un contre ; immunités totales réservées aux affixes ; aucun bonus seul > +30 %.

## 8. UI/UX

### Gestalt
- Similarité : un élément = une couleur + une icône + une forme de cadre, partout, et ces couleurs ne servent à rien d'autre.
- Proximité : synergies actives à côté de la grille ; stats collées au portrait.
- Région commune : une carte par mode à l'accueil ; rangées avant/arrière sur deux bandes distinctes.
- Clôture : silhouettes grises des monstres non obtenus ; barres de synergie segmentées (2/4).
- Continuité : Puits = chemin vertical continu ; types en cercles fléchés.
- Destin commun : monstres d'une synergie active qui pulsent ensemble ; lien caché = fil lumineux.
- Figure/fond : monstres saturés sur décor désaturé ; fenêtres sur fond assombri.
- Prägnanz : une info principale et un bouton principal par écran ; chiffres arrondis (12,4 k).

### Mobile
1. Fat finger : cibles ≥ 48 × 48 dp, espacées de ≥ 8 dp ; drag & drop avec le monstre affiché au-dessus du doigt et aimanté à la case ; alternative tap-tap ; annuler ; maintien appuyé pour les actions définitives.
2. Petit écran : une info principale, détail sur appui long, icônes plutôt que texte, police ≥ 12 sp.
3. Une main : barre de navigation en bas (5 onglets max : Accueil, Équipe, Grimoire, Puits, Boss), bouton principal en bas au centre, rien d'important en haut.
4. Interruptions : sauvegarde après chaque action, combat recalculable, jouable sans son (visuel + vibration), notifications sur demande.
5. Ressources : hors-ligne d'abord, file d'envoi des scores, 30 fps menus / 60 fps combat, APK < 100 Mo.
- Accessibilité : jamais la couleur seule.

## 9. Technique

- Godot 4 (GDScript), Android d'abord, portrait 360×640, pixel art 48×48 (icônes 16×16), filtre Nearest.
- `core/` : simulation pure (RefCounted, aucun nœud), seule source d'aléatoire `core/rng.gd`.
- Sauvegarde locale chiffrée (`FileAccess.open_encrypted_with_pass`). Gains hors-ligne calculés avec l'heure serveur.
- Supabase Free : auth anonyme (Google plus tard), RLS, tables `players`, `team_snapshots`, `scores`, `config`. Écriture des scores uniquement via l'Edge Function `submit_score` (V1 : vraisemblance ; V2 : re-simulation TypeScript avec combats de référence). Tâche GitHub Actions hebdo : rotation Titan/affixe, plafond, rang de référence, purge des scores quotidiens > 30 jours.
- Appels Supabase en REST via `HTTPRequest`, sans addon.

## 10. Roadmap

1. Prototype de combat — passage : un combat se regarde avec plaisir en x1, et changer un placement change le résultat.
2. MVP solo (24 monstres, 2 régions, expéditions, Puits 1–50, quotidiennes, sauvegarde, simulateur) — passage : 5 potes jouent une semaine et reviennent d'eux-mêmes.
3. En ligne (auth, classements Puits/Écho/Titan, vraisemblance) — passage : une semaine de Titan sans score aberrant.
4. Test fermé Google Play (12 testeurs, 14 jours) — passage : aucun monstre > 55 % de victoire.
5. Lancement (6 régions, 36 monstres, rattrapage).
6. V2 (Creux, Équilibrés, Puits de saison, re-simulation serveur, sauvegarde cloud, arène PvP async peut-être).
