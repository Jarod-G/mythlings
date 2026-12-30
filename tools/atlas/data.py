import json,os,datetime
R,A,B='refaire','ameliorer','bon'
S=[('Accueil et campement','a'),('Profil','b'),('Livre du Conteur','c'),('Conteur et atelier','d'),('Grimoire et monstres','e'),('Aventure','f'),('Combat','g'),('Événements','h'),('Marché','i'),('Autres fenêtres','j')]
N={
'a01_accueil':('Campement',B,"Le géant de pierre donne une vraie identité au jeu. Rien à toucher."),
'a02_accueil_reglages':('Réglages',B,"Clair et rangé."),
'a03_accueil_trophees':('Trophées',A,"Trois objets perdus sur une étagère vide. Montrer les places à remplir en ombre, avec la région à battre."),
'a04_accueil_trophee':('Un trophée',A,"On parle du trophée sans le montrer : le mettre en grand au-dessus du texte."),
'a05_accueil_visiteur':('Visiteur',A,"Il manque la silhouette du monstre dans la lettre."),
'a06_accueil_courrier':('Nouveautés',A,"Une pile de dates toutes pareilles. Ouvrir sur la dernière, avec une image par nouveauté."),
'a09_accueil_expeditions':('Retour d’expédition',B,"Lisible et joyeux."),
'a10_accueil_quetes':('Quêtes du jour',A,"Bon haut d’écran, mais le bas est vide. Étirer les cartes et montrer le coffre en grand."),
'a11_accueil_credits':('Crédits',B,"Suffisant."),
'a12_accueil_niveau_equipe':('Équipe',A,"Fond vert vide. Utiliser le sol du campement et rapprocher les monstres."),
'b01_profil':('Profil',A,"La moitié basse est vide. Y mettre la tenue du Conteur et les monstres favoris."),
'b02_profil_titres':('Choix du titre',A,"Une liste de texte. Montrer l’aperçu du nom avec le titre, et comment gagner les autres."),
'b03_profil_nom':('Nom et avatar',B,"Efficace."),
'c01_livre':('Livre',B,"Belle ambiance, icônes claires."),
'c03_livre_carnet':('Ce que je sais',B,"Donne envie de connaître la suite."),
'c05_livre_page':('Une page d’aide',B,"Courte et illustrée."),
'd01_conteur':('Conteur',B,"L’îlot est superbe. Il bougera avec les nouvelles animations.",'#1017'),
'd02_conteur_emplacement':('Choix d’un objet',A,"Beaucoup de texte par objet. Reprendre les cartes de l’atelier, avec la comparaison."),
'd03_conteur_apparence':('Apparence',R,"Une ligne et du vide. À remplacer par la garde-robe des 8 tenues.",'#1016'),
'd04_atelier_fabriquer':('Atelier, fabriquer',B,"Le nouvel établi fonctionne très bien.",'#1019'),
'd05_atelier_fusionner':('Atelier, fusionner',A,"Le nom d’un objet rare est vert au lieu de bleu, et la scène change de hauteur.",'#1019'),
'd06_atelier_forger':('Atelier, forger',A,"Les cartes sont coupées et la scène saute d’un outil à l’autre.",'#1019'),
'd07_atelier_recycler':('Atelier, recycler',A,"Même défaut que forger.",'#1019'),
'd08_atelier_collection':('Collection d’objets',A,"Des ombres noires sur du brun, sans décor. Une vitrine avec les objets trouvés en couleur."),
'e01_grimoire':('Grimoire',B,"Le meilleur écran de liste du jeu."),
'e02_grimoire_tri':('Tri',B,"Simple et rapide."),
'e03_grimoire_regions':('Récompenses de région',A,"Pas d’image de région. Mettre la nouvelle carte de chaque région en bandeau."),
'e04_grimoire_duos':('Duos',B,"Les énigmes donnent envie de chercher."),
'e05_fiche_stats':('Fiche, stats',B,"Dense mais claire, le monstre est mis en valeur."),
'e06_fiche_competences':('Fiche, compétences',B,"Lisible."),
'e07_fiche_histoire':('Fiche, histoire',B,"Le conte est bien présenté."),
'e08_fiche_non_capture':('Monstre non capturé',A,"Grand panneau vide. Montrer les niveaux où le trouver, avec un bouton pour y aller."),
'e09_reliques':('Reliques',B,"Le monstre au centre, c’est la bonne direction."),
'e10_reliques_unique':('Choisir une relique unique',R,"Une liste de texte, sans image. Remplacer par une vitrine : la relique, son effet, et la tête du monstre qui la porte."),
'e11_atouts':('Atouts',R,"Des boutons gris et du vide. Un arbre sur un seul écran.",'#1011'),
'e12_fiche_infos':('Aide du monstre',A,"Un mur de texte centré. Trois petites cartes : élément, rôle, lignée."),
'f01_carte':('Carte d’une région',R,"Décor plat. Les 4 nouvelles cartes sont prêtes et remplacent celle-ci."),
'f02_carte_regions':('Choix de la région',A,"Bon principe ; il profitera des nouvelles cartes."),
'f03_carte_niveau':('Fiche du niveau',B,"Refaite cette nuit, plus de vide."),
'f04_carte_gardien':('Fiche du gardien',B,"Même qualité que la fiche normale."),
'f05_carte_coffre':('Coffre de région',A,"Un simple message en bas. Ouvrir le coffre au centre, avec les gains qui sortent."),
'f06_placement':('Placement',A,"Clair, mais le sol est terne. Nouveaux fonds de combat en préparation."),
'f07_placement_choix':('Choisir un monstre',A,"Des lignes de texte. Reprendre les cartes du Grimoire, sur trois colonnes."),
'f08_placement_equipes':('Mes équipes',B,"Les étendards sont une belle idée."),
'f09_placement_niveau':('Monter l’équipe',A,"Le bouton du bas est vide quand il manque des Âmes : écrire combien il en manque."),
'g01_combat':('Combat',A,"Les effets sont beaux, le sol est gris. Nouveaux fonds en préparation."),
'g02_combat_pause':('Pause',B,"Parfait."),
'g03_victoire':('Victoire',A,"Le haut est superbe, puis un grand vide. Remonter le bouton ou agrandir les gains."),
'g04_defaite':('Défaite',B,"Dit pourquoi on a perdu et comment gagner, avec un bouton qui fait tout."),
'g05_bilan':('Bilan',R,"Cinq barres et un écran vide. Un podium des monstres, avec leur meilleure action."),
'g06_capture':('Capture',B,"Un vrai moment de récompense."),
'h01_evenements_jour':('Événements du jour',A,"Cartes noires et petites icônes. Une illustration par événement."),
'h02_evenements_semaine':('Événements de la semaine',A,"Même remarque que le jour."),
'h03_evenements_mois':('Événements du mois',A,"Presque vide. Montrer la saison de l’Arène et ses récompenses."),
'h04_echo':('Écho du jour',R,"Un petit monstre dans le noir. Un vrai décor d’affrontement et les récompenses visibles."),
'h05_titan':('Titan',R,"Le plus gros combat du jeu sur un fond vide. Le Titan doit remplir l’écran."),
'h06_puits':('Puits de l’Oubli',R,"Une liste d’étages. Un vrai puits qu’on descend, avec les gardiens dans les niches."),
'h07_mine':('Galeries',B,"Les nouveaux blocs changent tout."),
'h08_jardin':('Jardin',B,"Chaleureux."),
'h09_peche':('Pêche',B,"La canne et le décor vont bien ensemble."),
'h10_course':('Course',A,"Les coureurs se chevauchent au départ et la moitié basse est vide."),
'h11_defi':('Défi du Conteur',A,"Trop de texte avant de jouer. Le terrain et les adversaires d’abord."),
'h12_echos_perdus':('Échos perdus',B,"La tour est très réussie. Modèle à suivre pour le Puits."),
'h13_arene':('Arène, hors connexion',A,"Vu sans réseau : le message flotte dans le vide. À revoir aussi en ligne."),
'h14_classement':('Classement, hors connexion',A,"Aucun décor. Un podium pour les trois premiers."),
'i01_marche':('Marché',A,"Bas de l’écran vide. La boutique de la Couturière prendra une place.",'#1016'),
'i02_comptoir':('Comptoir des Écailles',B,"Prix et quantités se lisent d’un coup d’œil."),
'i03_comptoir_achat':('Achat de fragments',B,"Très clair : on voit ce qu’il restera."),
'i04_reliques_boutique':('Boutique de reliques',A,"Nouvelles images prêtes. Ajouter qui porte chaque relique."),
'i05_reliques_achat':('Achat d’une relique',A,"Montrer la relique en grand, c’est un achat important."),
'j01_rang':('Rang requis',B,"Explique quoi faire."),
}
out=[]
import io,base64
from PIL import Image
def img(f):
    b=io.BytesIO(); Image.open('cap/'+f).convert('RGB').save(b,'WEBP',lossless=True,quality=80,method=6); return 'data:image/webp;base64,'+base64.b64encode(b.getvalue()).decode()
for f in sorted(os.listdir('cap')):
    k=f[:-4]
    if k not in N: print('sans avis',k); continue
    n=N[k]; out.append({'id':k,'s':k[0],'n':n[0],'v':n[1],'t':n[2],'k':n[3] if len(n)>3 else '','im':img(f)})
print([k for k in N if not os.path.exists(f'cap/{k}.png')])
from collections import Counter; print(Counter(o['v'] for o in out),len(out))
os.makedirs('site',exist_ok=True)
json.dump({'date':datetime.date.today().isoformat(),'version':os.environ.get('SHA',''),'sections':S,'ecrans':out},open('site/ecrans.json','w'),ensure_ascii=False,indent=0)
