# Notes techniques — emprunts et retours

Points du code ajouté qui demandent une explication, à garder en tête pour l'oral.

## Atomicité : le retour l'est, l'emprunt ne l'est qu'à moitié

`services/database.js` (projet de départ) ouvre **une seule connexion**, partagée par toutes les requêtes. Une
transaction (`BEGIN … COMMIT`) sur cette connexion pourrait englober les requêtes d'autres utilisateurs arrivées au
même moment : on n'en utilise pas. Ce qui reste garanti :

- **Chaque requête SQL est atomique.** InnoDB exécute une requête en entier ou pas du tout ; sans transaction
  explicite, chaque requête est sa propre petite transaction (mode autocommit).
- **Le retour tient en une seule requête** : `UPDATE emprunts e JOIN livres l … SET e.date_retour_effective =
  CURRENT_DATE, l.statut = 'disponible' WHERE … AND e.date_retour_effective IS NULL`. Elle modifie deux lignes de
  deux tables, ensemble : jamais un emprunt rendu avec un livre resté `emprunté`. Deux retours simultanés : le second
  ne trouve plus `date_retour_effective IS NULL`, ne modifie rien et reçoit 404.
- **L'emprunt tient en deux requêtes** : `UPDATE livres … WHERE statut = 'disponible'` puis `INSERT INTO emprunts`.
  Chacune est atomique, et l'`UPDATE` conditionnel suffit à empêcher un double emprunt (deux demandes simultanées :
  201 et 409, testé). Mais **la paire ne l'est pas** : si l'`INSERT` échoue, le code remet le livre à `disponible`
  (compensation). Limite : un arrêt du serveur entre les deux laisserait un livre `emprunté` sans emprunt.
- **Pourquoi pas l'emprunt en une requête ?** MySQL ne sait pas *insérer* une ligne dans une table et *modifier* une
  ligne d'une autre dans la même instruction. Un `UPDATE … JOIN` ne modifie que des lignes qui existent déjà : ça
  marche pour le retour (deux lignes existantes), pas pour l'emprunt (une ligne à créer).
- **Amélioration** : un pool de connexions (`mysql2.createPool`) et une vraie transaction par emprunt.

## `isCalendarDate` : repérer une date qui n'existe pas

`router/loans.js` vérifie la date de retour en deux temps :

1. **La forme**, avec la regex `^\d{4}-\d{2}-\d{2}$` : 4 chiffres, tiret, 2 chiffres, tiret, 2 chiffres.
   `2026-02-30` et même `2026-13-45` passent ce test.
2. **Le calendrier**, grâce à un comportement de JavaScript : quand on construit une date avec des valeurs qui
   débordent, il ne lève pas d'erreur, il **reporte le surplus** sur l'unité suivante (le 30 février devient le
   2 mars). On construit donc la date, puis on relit ses composants : s'ils ont changé, JavaScript a dû corriger, la
   date n'existait pas.

| Entrée | `Date.UTC(année, mois - 1, jour)` donne | Composants relus (année / mois / jour) | Résultat |
| --- | --- | --- | --- |
| `2026-12-15` | 15 décembre 2026 | 2026 / 11 / 15, identiques | vraie date |
| `2026-02-30` | 2 mars 2026 (débordement) | 2026 / 2 / 2, différents | refusée |
| `2026-13-01` | 1er janvier 2027 | 2027 / 0 / 1, différents | refusée |
| `2028-02-29` | 29 février 2028 (année bissextile) | identiques | vraie date |

- **Pourquoi `month - 1` ?** En JavaScript, les mois vont de **0** (janvier) à **11** (décembre), alors que
  `2026-12-15` écrit décembre 12. On retire 1 pour construire la date, et on compare avec `getUTCMonth()`, qui
  renvoie lui aussi 0 à 11. Années et jours ne sont pas décalés.
- **Pourquoi UTC ?** Pour travailler hors de tout fuseau horaire : avec une date en heure locale, le résultat
  dépendrait du fuseau du serveur et des changements d'heure.
- La limite « entre demain et 30 jours » est vérifiée ensuite **par la base** (`CURRENT_DATE`), la même horloge que
  celle qui remplit `date_emprunt`.

## Dates renvoyées par SQL (`DATE_FORMAT`) et non par `mysql2`

Une colonne `DATE` contient un **jour sans heure** (`2026-10-23`) ; un objet `Date` JavaScript est un **instant**
(millisecondes depuis 1970). Pour passer de l'un à l'autre, `mysql2` choisit **minuit dans le fuseau du serveur** :

1. minuit le 23/10 à Paris (UTC+2 en octobre) = le **22/10 à 22 h UTC** ;
2. `res.json()` écrit les `Date` en UTC : `"2026-10-22T22:00:00.000Z"` ;
3. le front lit `2026-10-22` : **la veille**.

Constaté au premier test, et visible dans le code existant (« Année de publication : 2023-11-13T23:00:00.000Z » pour
un livre du 14/11). Le bug dépend de la machine : Render tourne en UTC, où il n'apparaîtrait pas. Les routes
d'emprunt renvoient donc `DATE_FORMAT(…, '%Y-%m-%d')`, une chaîne, sans conversion ; le front l'affiche en
`JJ/MM/AAAA` en découpant la chaîne, sans objet `Date`. Alternative non retenue : l'option `dateStrings: true` dans
`database.js`, qui modifierait aussi les routes existantes.
