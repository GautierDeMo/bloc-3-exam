# Choix technologiques — emprunts et retours

Ce que l'application utilisait déjà, ce que la fonctionnalité réutilise, et ce qui a été ajouté, avec la raison de
chaque choix. Point de départ : commit `267734d` (projet fourni).

## 1. Existant (rappel)

Imposé par le projet de départ et par le cahier des charges (3.1 : HTML, CSS, JavaScript côté front ; JavaScript
côté serveur). Le projet fourni n'avait pas de `package-lock.json` : les versions ci-dessous sont celles que le
premier `npm i` a résolues dans les plages de ses `package.json` (par exemple `^4.19.2` → Express 4.22.3).

| Brique | Rôle | Version |
| --- | --- | --- |
| Node.js + Express | API REST ; chaîne de middlewares (lecture du cookie, vérification du JWT) | Node non imposé, Express 4.22 |
| mysql2 | Accès à la base, requêtes préparées (`?`) | 3.26 |
| jsonwebtoken + cookie-parser | Session : JWT signé, dans un cookie `httpOnly` (cahier 3.2, sessions sécurisées) | 9.0 / 1.4 |
| bcrypt | Hachage des mots de passe (cahier 3.2) | 5.1 |
| React + React Router, construit par Vite | Front monopage, routes côté client | 18.3 / 6.30, Vite 5.4 |
| MySQL | Base de données : `config/library.sql`, export phpMyAdmin d'un serveur MySQL 8.0.31 | 8.0 |

## 2. Réutilisé

La place de chaque pièce est sur le [diagramme d'architecture](modelisation.md#1-architecture).

- **`authenticateToken`** (`server.js`) : protège toutes les routes `/api/loans` et fournit `req.user` lu dans le
  jeton.
- **`services/database.js`** : la connexion `mysql2` existante, utilisée en `async/await` grâce à `.promise()`.
- **Cookie JWT posé par `/api/users/login`** : le front n'a rien à stocker, chaque `fetch` l'envoie
  (`credentials: 'include'`).
- **`/api/session`** : `BorrowForm` s'en sert pour savoir si l'utilisateur est connecté.
- **Colonne `livres.statut`** : reste la source de la disponibilité d'un livre ; l'emprunt et le retour la mettent à
  jour.
- **Gabarit `Template` et `SideBar`** : la page « Mes emprunts » s'affiche dans le gabarit commun ; la barre latérale
  porte le lien et l'alerte de retard.
- **Charte de `style.css`** : bleu `#007BFF`, gris `#6C757D`, Roboto, styles de tableaux.

## 3. Ajouté

| Choix retenu | Pourquoi |
| --- | --- |
| Aucune nouvelle dépendance | La stack suffit : requêtes préparées de `mysql2` contre l'injection SQL, échappement automatique de React contre le XSS, `Date` de JavaScript pour les dates |
| Table `emprunts` (`config/loans.sql`), clés étrangères `RESTRICT`, `CHECK` sur les dates | Structure imposée par le cahier (4.3) ; historique conservé ; règle des 30 jours garantie aussi par la base (détail dans `schema-bdd.md`) |
| `router/loans.js`, monté derrière le `authenticateToken` existant | Une seule vérification du JWT, sans recopier le secret ; l'utilisateur vient toujours du jeton, jamais du corps de la requête |
| `async/await` sur la connexion existante (`.promise()`) | L'emprunt en deux temps et sa compensation restent lisibles ; la connexion unique de `database.js` est gardée |
| Emprunt : `UPDATE … WHERE statut = 'disponible'`, puis `INSERT`, puis compensation en cas d'échec | Empêche le double emprunt sans transaction, impossible sur la connexion partagée (voir `notes-techniques.md`) |
| Retour : un seul `UPDATE emprunts JOIN livres` | Emprunt et livre mis à jour ensemble, de façon atomique |
| Même réponse 404 pour un emprunt inconnu, d'un autre ou déjà rendu | Ne rien révéler des emprunts des autres utilisateurs |
| Date validée deux fois : jour réel (`isCalendarDate`), puis bornes comparées en SQL à `CURRENT_DATE` | Refuser `2026-02-30` ; même horloge que celle qui remplit `date_emprunt` |
| Dates renvoyées en chaînes par `DATE_FORMAT` ; `utils/dates.js` côté front | Éviter le décalage d'un jour de `mysql2` ; dates affichées sans objet `Date` |
| Retard calculé à la lecture, pas stocké | Pas de tâche planifiée ni de donnée qui se périme ; message affiché sur le compte (choix d'interprétation) |
| `BorrowForm`, dans la page détail d'un livre | On emprunte là où l'on voit le livre ; date de retour proposée à J+30, bornée de J+1 à J+30 |
| Page `MyLoans` (`/loans`), retour confirmé dans la page | Historique complet avec dates prévue et effective ; la confirmation évite un retour par erreur |
| Alerte dans `SideBar`, rafraîchie par l'événement `loans-changed` | Le rappel est visible sur toutes les pages une fois connecté, et se met à jour après un emprunt ou un retour sans recharger |
| `styles/loans.css`, classes dédiées | Les styles globaux du projet (`button`, `form`, `index.css`) cassaient les nouveaux éléments |
| Proxy Vite `/api` | En local, front et API sur la même origine, comme en production, sans modifier le CORS |
| MariaDB 11.8 à la place de MySQL, en local via `docker-compose.yml` | Moteur de la base de production (alwaysdata) ; `library.sql` s'y charge tel quel (testé) ; base locale recréée avec ses données de démo en une commande ; le MySQL installé sur la machine était inutilisable |
| Réglages de la base et `JWT_SECRET` lus dans l'environnement, TLS si `DB_SSL=true` | La base de production n'est pas en local et exige TLS ; le secret JWT du projet fourni était public (jeton admin forgeable en ligne) ; les valeurs locales restent en défaut |
| `package-lock.json` (racine et `client/`) | Versions figées : `npm ci` réinstalle exactement les mêmes, en local comme sur Render |
| Script `npm start` (`node app.js`) | Commande de démarrage de Render ; le script existant `prod` lance `nodemon`, un outil de développement qui relance le serveur à chaque modification |
