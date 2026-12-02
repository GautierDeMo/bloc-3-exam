# Procédure de tests — emprunts et retours

Deux parties : un script automatisé qui appelle l'API réelle de l'extérieur (boîte noire) et vérifie les contraintes
dans la base, puis une liste de vérifications manuelles de l'interface, pour ce qu'un script d'API ne voit pas.

## 1. Lancer le script

Prérequis : `curl`, `node`, `docker`, la base lancée (`docker compose up -d`) et l'API lancée (`node app.js`).

```bash
./tests/loans.api.test.sh
```

Script : [`tests/loans.api.test.sh`](../tests/loans.api.test.sh). Il crée deux utilisateurs de test (A et B), travaille
sur un livre disponible, et supprime tout ce qu'il a créé à la fin, même après un échec ; il peut être rejoué. Il
refuse de tourner sur une autre machine que `localhost` (variable `API_URL`, `ALLOW_REMOTE=1` pour forcer). Code de
sortie non nul si un test échoue.

## 2. Scénarios automatisés

| # | Scénario | Résultat attendu |
| --- | --- | --- |
| 1-4 | Inscription et connexion des utilisateurs A et B | 200 |
| 5 | Liste des emprunts sans cookie | 401 |
| 6 | Emprunt sans cookie | 401 |
| 7 | Jeton falsifié dans le cookie | 403 |
| 8 | Identifiant de livre non numérique | 400 |
| 9 | Date de retour `2026-02-30` (n'existe pas) | 400 |
| 10 | Date de retour aujourd'hui | 400 |
| 11 | Date de retour dans 31 jours | 400 |
| 12 | Livre inconnu | 404 |
| 13 | Livre déjà emprunté | 409 |
| 14 | Injection SQL dans l'identifiant du livre (`4 OR 1=1`) | 400 |
| 15 | Injection SQL dans la date (`' OR '1'='1`) | 400 |
| 16 | Après ces refus, le livre est toujours disponible | statut `disponible` en base |
| 17 | A emprunte le livre pour 30 jours, le corps de la requête prétend agir pour B | 201 |
| 18 | L'emprunt est enregistré au nom de A (le jeton), pas de B | `id_utilisateur` = A en base |
| 19 | La date d'emprunt est posée par la base | aujourd'hui |
| 20 | Le livre passe à `emprunté` | statut en base |
| 21 | La liste de A montre l'emprunt et sa date de retour prévue | date J+30 |
| 22 | B emprunte le même livre | 409 |
| 23 | La liste de B ne montre pas l'emprunt de A | absent |
| 24 | B signale le retour de l'emprunt de A | 404 |
| 25 | L'emprunt de A est toujours en cours | `date_retour_effective` NULL |
| 26 | Emprunt commencé il y a 30 jours | pas en retard |
| 27 | Emprunt commencé il y a 31 jours | en retard |
| 28 | Identifiant d'emprunt non numérique | 400 |
| 29 | A signale le retour du livre en retard | 200 |
| 30 | La date de retour effective est enregistrée | aujourd'hui |
| 31 | Le livre redevient `disponible` | statut en base |
| 32 | L'historique de A garde l'emprunt rendu | date de retour affichée |
| 33 | A signale le retour une seconde fois | 404 |
| 34 | A et B empruntent le même livre au même instant | un 201 et un 409 |
| 35 | Un seul emprunt en cours sur ce livre | 1 en base |
| 36 | Insertion directe en base d'un emprunt de 31 jours | refusée (`CHECK`) |
| 37 | Insertion directe avec un utilisateur inconnu | refusée (clé étrangère) |
| 38 | Suppression directe d'un livre qui a des emprunts | refusée (`RESTRICT`) |

Pas de test XSS : la fonctionnalité n'a aucun champ de texte libre (identifiant et date, tous deux validés).

## 3. Vérifications manuelles de l'interface

Comptes de démo : `marc@lord.com` (a un emprunt de démo de plus de 30 jours) et `john@smith.com`, mot de passe
`azerty`. Base remise à l'état de démo par `docker compose down -v && docker compose up -d` (efface les données
locales).

### Visiteur (non connecté)

- [ ] Détail d'un livre disponible : « Ce livre est disponible. Connectez-vous pour l'emprunter. », sans formulaire.
- [ ] Liste des livres : aucun lien « Emprunter ».
- [ ] `/loans` : « Connectez-vous pour voir vos emprunts ».
- [ ] Barre latérale : ni lien « Mes emprunts », ni alerte.

### Utilisateur connecté

- [ ] Barre latérale : alerte rouge « 1 emprunt dépasse 30 jours » sur toutes les pages, et lien « Mes emprunts ».
- [ ] Liste des livres : lien « Emprunter » uniquement sur les livres disponibles.
- [ ] Détail d'un livre disponible : date de retour pré-remplie à J+30 ; le calendrier ne propose rien avant J+1 ni
  après J+30.
- [ ] « Emprunter ce livre » : message « Livre emprunté, retour prévu le JJ/MM/AAAA » et lien « Voir mes emprunts » ;
  le formulaire disparaît.
- [ ] Détail d'un livre emprunté : « Ce livre est actuellement emprunté. »
- [ ] « Mes emprunts » : bandeau de rappel avec le titre du livre en retard, ligne en retard surlignée, badges « En
  retard », « En cours », « Rendu le … » ; dates sans décalage d'un jour.
- [ ] « Signaler le retour » : « Confirmer le retour ? » avec « Oui » et « Annuler » ; « Annuler » ne change rien.
- [ ] « Oui » : « Retour enregistré, merci ! », badge « Rendu le » à la date du jour ; si c'était le seul retard, le
  bandeau et l'alerte de la barre latérale disparaissent sans recharger la page.
- [ ] Connecté avec l'autre compte : les emprunts du premier n'apparaissent pas.

## 4. Dernière exécution

2026-12-02 à 16:25, base locale MariaDB 11.8 avec les données de démo : **38/38 tests réussis**, deux exécutions de
suite (le nettoyage remet la base dans son état de démo). Relancé à 17:30 après la refonte de lisibilité du script
(`3855286`) : 38/38. Les vérifications manuelles ont été parcourues dans Chrome
et WebKit, sur ordinateur et téléphone, avec l'outil de vérification visuelle (captures pour la présentation).
