# Exigences — Sujet 1 Bloc 3 : Gestion des Emprunts et Retours

Sources, lues en entier le 2026-12-02 :

- `mdf272bloc3sujet1javascript.pdf` (sujet, 2 pages)
- `mdf272bloc3sujet1javascriptcahierdescharges.pdf` (cahier des charges, 6 pages) — le sujet renvoie au **point 2.3
  Emprunts**, au **point 4.3 Table "Emprunts"** pour la base, à la charte graphique (point 5) et à la sécurité (point 3.2)
- Projet de départ : <https://github.com/EduJALM/BC3SJ1-JAVASCRIPT> (dernier commit amont `c9c8e51`, 2026-11-25)

Durée : **4 heures**, fin à **18 h** : présentation à déposer sur Managexam **avant** (aucun dépôt possible après).

## Contexte

- Projet existant : API Node.js / Express 4 (`app.js` → `server.js`, routeurs `router/books.js` et
  `router/users.js`), MySQL via `mysql2` (callbacks, requêtes préparées `?`), JWT dans un cookie `httpOnly`, mots de
  passe `bcrypt`. Front React 18 + Vite 5 + React Router 6 dans `client/`, CSS classique (`style.css`), build vers
  `webpub/` servi par Express.
- Lancement local (README) : `npm i` à la racine et dans `client/`, import de `config/library.sql`, puis `node app.js`
  (port 3000) et `cd client && npm run dev` (port 5173, le README dit 5174).
- Comptes de test : `john@smith.com` (admin) et `marc@lord.com` (utilisateur), mot de passe `azerty`.
- Tables existantes : `livres` (`statut` ENUM `'disponible'`/`'emprunté'`), `utilisateurs`. **La table `emprunts`
  n'existe pas**. Aucune clé étrangère.
- Commit initial : `267734d` = import du projet de départ tel quel (base de « ce qu'on a ajouté »).
- Fonctionnalité demandée : un utilisateur connecté emprunte un livre disponible pour 30 jours maximum, voit
  l'historique de ses emprunts, est averti d'un retard, et déclare le retour.

## Exigences fonctionnelles

| # | Exigence | Citation du sujet | Statut |
| --- | --- | --- | --- |
| F1 | Seul un utilisateur authentifié peut emprunter | « Un utilisateur authentifié peut emprunter un livre disponible » | fait (`0e4a12b`, `9dc7001`) : `router/loans.js` derrière `authenticateToken` ; sans cookie → 401 (curl), invitation à se connecter (navigateur) |
| F2 | Seul un livre disponible peut être emprunté (refus sinon, y compris si deux demandes arrivent en même temps) | « emprunter un livre disponible » | fait (`0e4a12b`, `9dc7001`) : livre emprunté → 409 ; deux emprunts simultanés du même livre → 201 et 409 (curl) |
| F3 | L'utilisateur choisit la date de retour prévue au moment de l'emprunt | 2.3 : « en spécifiant la date de retour prévue » | fait (`0e4a12b`, `9dc7001`) : champ date de `BorrowForm.jsx`, J+30 par défaut, bornes J+1 à J+30 |
| F4 | La date de retour prévue ne dépasse pas 30 jours après la date d'emprunt (contrôle côté serveur) | « Chaque emprunt est limité à 30 jours » | fait (`0e4a12b`, `9dc7001`) : J+31 et jour même → 400 (API) ; `CHECK` en base en plus |
| F5 | Emprunter fait passer le livre à `emprunté` | 4.2 : « statut : Statut d'emprunt du livre (disponible ou emprunté) » | fait (`0e4a12b`, `9dc7001`) : statut `emprunté` après le 201 (curl) |
| F6 | Un message de retard apparaît sur le compte de l'utilisateur, sans action de sa part, **uniquement** quand un emprunt non rendu dure depuis plus de 30 jours (`date_emprunt` + 30 jours dépassée) ; rien avant | Sujet : « Après cette période, des rappels automatiques sont envoyés à l'utilisateur » ; 2.3 : « Un message apparaît sur le compte de l'utilisateur si l'emprunt dépasse 30 jours » | fait (`0e4a12b`, `9dc7001`) : alerte dans la barre latérale (toutes les pages) + bandeau sur « Mes emprunts » ; emprunt de démo à 40 jours, Chrome et WebKit |
| F7 | L'utilisateur voit **tous** ses emprunts (en cours et rendus) | « voir tous les livres qu'ils ont empruntés » ; 2.3 « visualiser leurs emprunts » | fait (`0e4a12b`, `9dc7001`) : `GET /api/loans` + `MyLoans.jsx` (en cours et rendus) |
| F8 | Chaque emprunt affiche sa date de retour prévue | « et la date de retour prévue » | fait (`0e4a12b`, `9dc7001`) : colonne « Retour prévu le » |
| F9 | L'utilisateur déclare le retour d'un livre, à tout moment (avant ou après l'échéance) | « signaler un retour de livre » ; 2.3 « à tout moment déclarer le retour » | fait (`0e4a12b`, `9dc7001`) : bouton « Signaler le retour » + confirmation ; parcours emprunt → retour dans Chrome |
| F10 | Le retour enregistre la date de retour effective et remet le livre à `disponible` | 4.3 : « date_retour_effective : Date de retour effective » | fait (`0e4a12b`, `9dc7001`) : `date_retour_effective` et statut `disponible` en une seule requête (curl) |
| F11 | Un utilisateur ne voit et ne rend que **ses** emprunts | « leurs emprunts » ; 3.2 « éviter des usurpations d'identité ou des accès non autorisés » | fait (`0e4a12b`, `9dc7001`) : liste filtrée sur `req.user.id` ; rendre l'emprunt d'un autre → 404 (curl) |
| F12 | Une interface d'emprunt dans le front (bouton sur la liste / le détail du livre, page « Mes emprunts ») | « Interface d'emprunt » | fait (`0e4a12b`, `9dc7001`) : `BorrowForm.jsx` (détail du livre), `MyLoans.jsx` (`/loans`), lien « Emprunter » dans la liste |

## Contraintes

| # | Contrainte | Citation du sujet | Statut |
| --- | --- | --- | --- |
| C1 | Table `emprunts` conforme au 4.3 : `id_emprunt`, `id_utilisateur`, `id_livre`, `date_emprunt`, `date_retour_prevue`, `date_retour_effective` (NULL tant que non rendu), types INT / DATE | 4.3 (tableau) | fait : `996f1bf`, testé sur MySQL 8.0 et MariaDB 11.8 |
| C2 | Relations : `id_utilisateur` → `utilisateurs.id`, `id_livre` → `livres.id` (clés étrangères `ON DELETE RESTRICT`) | 4.3 : « Référence à l'ID de l'utilisateur / du livre » ; sujet : « tables concernées … avec leurs relations » | fait : `996f1bf`, refus testés (id inconnu, suppression d'un parent) |
| C3 | Back-end en JavaScript, front en HTML / CSS / JS (stack existante conservée) | 3.1 | fait (`0e4a12b`, `9dc7001`) : Express et React existants, aucune dépendance ajoutée |
| C4 | Sessions sécurisées : routes d'emprunt protégées par le JWT du cookie, identité lue dans le jeton, jamais dans le corps de la requête. Protection posée au branchement dans `server.js` avec le `authenticateToken` existant (`router.use('/api/loans', authenticateToken, loansRouter)`) : le secret n'est pas recopié | 3.2 « Sessions sécurisées » | fait (`0e4a12b`, `9dc7001`) : `server.js`, `req.user.id` seul utilisé |
| C5 | Intégrité : emprunt et changement de statut du livre atomiques (transaction ou `UPDATE … WHERE statut = 'disponible'` + contrôle des lignes modifiées) | Sujet : « garantir la confidentialité, l'intégrité et la sécurité des données » | fait (`0e4a12b`, `9dc7001`) : `UPDATE` conditionnel + compensation ; retour en une requête |
| C6 | Requêtes SQL préparées, entrées validées côté serveur (id numérique, date valide), erreurs sans détail technique ni plantage du serveur | Idem | fait (`0e4a12b`, `9dc7001`) : requêtes préparées, `bookId` / id / date validés, aucun `throw`, 500 générique |
| C7 | Aucun secret en dur dans le code ajouté : lu par variable d'environnement, `.env` non versionné, `.env.example` fourni | Règle de l'équipe ; 3.2 | fait : aucun secret ajouté ; `DB_*` et `JWT_SECRET` lus dans l'environnement (`351ad64`), noms et rôles dans `docs/deploiement.md` |
| C8 | Charte graphique : bleu `#007BFF` (boutons, liens, en-têtes), gris `#6C757D` (texte, bordures), fond blanc, police Roboto (Arial pour notes), icônes d'une bibliothèque uniforme (FontAwesome ou Material Icons) | 5.1 à 5.4 | fait en partie (`9dc7001`) : couleurs de la charte, police Roboto chargée (`client/index.html`) ; icônes non faites (amélioration) |
| C9 | Le nouveau front suit les composants et le style existants (`Template`, `style.css`, `fetch` + `credentials: 'include'`) | Cohérence avec l'existant | fait (`0e4a12b`, `9dc7001`) : `Template`, `fetch` + `credentials: 'include'`, classes dédiées dans `styles/loans.css` |

## Livrables

| # | Livrable | Skill | Où | Statut |
| --- | --- | --- | --- | --- |
| L1 | Présentation PowerPoint ou PDF, **nommée avec nom et prénom**, déposée sur Managexam avant la fin des 4 h | `exam-presentation` | Managexam ; exports dans `presentation/` (non versionné) | fait : `presentation/DE-MAUROY-Gautier-bloc3-emprunts.pptx` et `.pdf` (17 slides, export Canva), déposée sur Managexam ; version aux couleurs de la charte pour l'oral : `…-oral.pptx` / `.pdf` |
| L2 | Introduction : importance d'une gestion efficace des emprunts et retours pour une librairie | `exam-presentation` | présentation | fait : slide 2 |
| L3 | Modélisation : architecture choisie, flux de données, interaction utilisateur | `exam-modelling` | `docs/modelisation.md` + présentation | fait : `b5621c4`, slides 5 à 8 (architecture, cas d'utilisation, séquences emprunt et retour) |
| L4 | Schéma de la base : tables concernées par l'emprunt et le retour, avec leurs relations | `exam-db-schema` | `docs/schema-bdd.md` + présentation | fait : `docs/schema-bdd.md`, slide 10 |
| L5 | Choix technologiques : justification des langages, frameworks et outils | `exam-components` | `docs/choix-composants.md` + présentation | fait : `docs/choix-composants.md`, slide 9 |
| L6 | Implémentation de la sécurité : confidentialité, intégrité, sécurité des données | — | présentation (+ failles héritées ci-dessous) | fait : slides 11 (sécurité, avec extrait de code) et 12 (limites) |
| L7 | Tests : tests effectués, problèmes rencontrés, solutions | `exam-test-procedure` | `docs/procedure-tests.md` + présentation | fait : `tests/loans.api.test.sh` 38/38, `docs/procedure-tests.md`, slide 13 |
| L8 | Démonstration : captures (ou partage d'écran) de l'application **en local**, étapes d'emprunt **et** de retour | `exam-browser-check` | présentation | fait : slides 3 et 4 (emprunt, mes emprunts, retour), captures locales |
| L9 | Extraits de code | `exam-presentation` | présentation | fait : extrait de `router/loans.js`, slide 11 |
| L10 | Conclusion : réflexions, améliorations possibles, perspectives | `exam-presentation` | présentation | fait : slide 16 |
| L11 | Code source versionné | `split-and-commit` | <https://github.com/GautierDeMo/bloc-3-exam> | fait : `main` poussé, dépôt public |
| L12 | Site déployé en ligne (voulu, fait **en dernier** si le temps le permet) | `exam-deployment` | Render (API + front) + base alwaysdata | fait : <https://bloc-3-exam.onrender.com> (commit `816e5b4`), vérifié en ligne en lecture seule (curl, Chrome et WebKit) ; `docs/deploiement.md` |

La présentation doit contenir, dans cet ordre : Introduction, Modélisation de l'application, Schéma de la Base de
Données, Choix technologiques, Implémentation de la sécurité, Tests, Démonstration (captures + extraits de code),
Conclusion.

## Choix d'interprétation

| Passage du sujet | Choix retenu | Raison |
| --- | --- | --- |
| Sujet : « des rappels automatiques sont envoyés » / cahier 2.3 : « Un message apparaît sur le compte de l'utilisateur » | Message affiché automatiquement sur le compte (bandeau calculé à chaque chargement, sans action de l'utilisateur). Pas d'e-mail. | Le sujet renvoie au 2.3, qui décrit un message sur le compte. Un e-mail demande un service SMTP tiers, un secret de plus et une tâche planifiée : hors du temps imparti. E-mail + tâche planifiée = amélioration (conclusion). |
| « Chaque emprunt est limité à 30 jours » + « en spécifiant la date de retour prévue » | Date proposée par défaut à J+30, modifiable entre demain et J+30 ; refus côté serveur au-delà. | Concilie les deux phrases ; la limite est appliquée par l'API, pas seulement par le formulaire. |
| « Après cette période » / « si l'emprunt dépasse 30 jours » | Message seulement quand un emprunt non rendu a plus de 30 jours (`date_emprunt` + 30 jours dépassée). Rien avant, même si la `date_retour_prevue` choisie est plus proche et dépassée. | Lecture littérale du sujet et du cahier (décision de l'utilisateur). |
| « voir tous les livres qu'ils ont empruntés » | Historique complet : emprunts en cours **et** rendus, avec dates prévue et effective. | « tous » ; un historique limité aux emprunts en cours ne serait pas un historique. |
| « déclarer le retour » | Le retour déclaré par l'emprunteur est immédiat (pas de validation par un gestionnaire). Seul l'emprunteur peut rendre son emprunt. | Le cahier dit « déclarer » ; une validation admin = amélioration. |
| Vue admin de tous les emprunts, limite du nombre d'emprunts simultanés, prolongation | Non faits. | Pas demandés ; cités en amélioration. |
| Présentation : « l'application déployée en local » | La démo et les captures se font en local. Le déploiement en ligne est voulu (L12) mais fait en dernier, une fois tout le reste terminé, et chaque déploiement avec l'accord de l'utilisateur. | Le sujet dit « en local » ; le déploiement est un plus, pas une condition. |
| Failles du projet de départ (liste ci-dessous) | On corrige seulement ce qui empêche le projet de tourner en local et en production (voir « Correctifs bloquants »). Les autres failles, secret JWT compris, sont notées et comprises pour l'oral, et corrigées à la fin seulement si tout le prévu est fini. | Le sujet porte sur les emprunts ; le code ajouté, lui, est sécurisé et n'introduit aucun secret. |
| C5 « intégrité » alors que `services/database.js` n'ouvre qu'**une connexion partagée** (`createConnection`) | Pas de transaction SQL (sur une connexion partagée, une transaction peut englober les requêtes d'autres utilisateurs)  ; la connexion reste unique (`database.js` ne lit que ses réglages dans l'environnement depuis `351ad64`). Emprunt en deux temps : `UPDATE livres … WHERE statut = 'disponible'` (atomique, garantit qu'un livre n'est jamais emprunté deux fois), puis `INSERT` de l'emprunt ; si l'`INSERT` échoue, le livre est remis à `disponible` (compensation). Limite documentée : un arrêt du serveur entre les deux requêtes laisserait un livre `emprunté` sans emprunt. Amélioration : un pool (`createPool`) et une vraie transaction. | La connexion unique est un choix du projet de départ, pas de notre demande ; on la documente comme limite. |
| Langue des fichiers existants | Chaque fichier modifié garde sa langue actuelle (messages et commentaires français conservés) ; tout nouveau fichier de code est en anglais ; le texte affiché à l'écran est en français. | Retraduire l'existant ne rapporte rien en 4 h. |
| Noms SQL | Table et colonnes en français, exactement comme le 4.3 (`emprunts`, `id_emprunt`, …) ; identifiants JavaScript en anglais. | Cohérence avec `livres` / `utilisateurs` et avec le cahier, que le jury a sous les yeux. |

## Oral

20 min de présentation avec support visuel, puis 10 min de questions.

## Correctifs bloquants (seules modifications de l'existant avant la fin)

| # | Correctif | Pourquoi | Statut |
| --- | --- | --- | --- |
| B1 | `app.js` : `baseUrl` et `path` non définis ; port lu dans `PORT` (comme dans la version d'origine du formateur) | Le serveur plante au démarrage, en local comme en production ; Render impose son port | fait : `991c612`, démarrage vérifié |
| B2 | `client/vite.config.js` : proxy `/api` → `http://localhost:3000` | En local, le front (5173) ne joint pas l'API ; le proxy évite de toucher au CORS et reproduit la production (même origine) | fait : `991c612`, livres, connexion et session testés via `localhost:5173/api` |
| B3 | `.gitignore` : ignorer `webpub/` | Dossier de build du front (`vite build` → `../webpub`), régénéré à chaque build | fait : `991c612` |
| B4 | Réécriture Render `/api/*` vers l'API | Même rôle que B2 en production ; au moment du déploiement (L12) | fait : `/api/*` réécrit vers l'API, lien direct `/loans` servi, cookie posé sur le domaine du front |
| B5 | Base locale : `docker-compose.yml` (MariaDB 11.8, init `library.sql` puis `loans.sql`) | MySQL Homebrew inutilisable ; même moteur que la production | fait : `996f1bf`, `database.js` d'origine connecté |
| B6 | README : lancement local à jour (`docker compose up -d`, proxy, plus besoin de commenter `vite.config.js`) | Le correcteur doit pouvoir lancer le projet | fait (`5571a58`) : `README.md` (`docker compose up -d`, `npm ci`, proxy, tests, version en ligne) |

`client/.env` et `client/.env.production` restent ignorés par le `.gitignore` : ils ne contiennent que `VITE_BASE_URL`,
et sans eux le code retombe sur `/`, ce qui convient avec le proxy (B2) et en production. La copie locale de
`client/.env` (qui court-circuitait le proxy) a été mise de côté, hors du projet.

Piège noté pour le code ajouté : `mysql2` renvoie une colonne `DATE` comme un objet `Date` à minuit heure de Paris, ce
qui donne la veille en JSON (`2026-10-23` → `2026-10-22T22:00:00Z`). Les routes d'emprunt renvoient donc les dates
formatées par SQL (`DATE_FORMAT(…, '%Y-%m-%d')`), sans modifier `database.js`.

## Failles et défauts hérités

À noter pour l'oral ; corrigées à la fin seulement si le temps le permet. Sécurité d'abord.

- `router/users.js` `POST /register` : le `role` est lu dans le corps de la requête → n'importe qui peut s'inscrire
  **admin** (élévation de privilèges).
- `router/users.js` `PUT /:id` : tout utilisateur connecté peut modifier **n'importe quel** compte, rôle compris
  (IDOR + affectation de masse).
- `router/users.js` `GET /:id` et `GET /` : `SELECT *` renvoie le hash du mot de passe ; `GET /:id` accessible à tout
  utilisateur connecté pour n'importe quel id.
- `router/books.js` : `POST`, `PUT`, `DELETE` **sans authentification ni rôle** (le cahier les réserve à l'admin).
  Pas de CAPTCHA sur l'ajout (cahier 2.2).
- `router/users.js` `GET /pass/:pass` : route de test exposée (« For Test Only »).
- `server.js` et `router/users.js` : secret JWT en dur (`"HelloThereImObiWan"`), dupliqué ; `services/database.js`,
  `config/library.sql` et `docs/MySQL.md` : mot de passe MySQL en dur et versionné (dépôt public). **Corrigé pour la
  production** (`351ad64`) : `JWT_SECRET` et `DB_*` lus dans l'environnement, secret généré sur Render (un jeton
  forgé avec l'ancien secret est refusé en ligne : 403). Reste : les anciennes valeurs servent de valeurs par défaut
  en local, et le secret reste dupliqué dans deux fichiers.
- Connexion : messages distincts « Utilisateur non trouvé » / « Mot de passe incorrect » (énumération des comptes),
  jeton aussi renvoyé dans le JSON (annule l'intérêt de `httpOnly`), cookie `secure: false`, aucune limite de
  tentatives.
- `server.js` `POST /api/logout` : `req.session.destroy()` sans `express-session` → erreur ; le cookie n'est jamais
  effacé, le JWT reste valide 2 h.
- `if (err) throw err` dans les callbacks SQL : une erreur SQL fait tomber le serveur (déni de service).
- `server.js` : CORS limité à `https://exam.andragogy.fr` → le front local (`localhost:5173`) ne peut pas appeler
  l'API sur le port 3000 avec les cookies.
- `app.js` : `baseUrl` et `path` non définis → **le serveur plante au démarrage** (`ReferenceError`).
- `router/users.js` : `GET /user-role` déclarée après `GET /:id` → jamais atteinte, donc les boutons admin du détail
  d'un livre ne s'affichent jamais.
- `router/books.js` `POST` : `res.staus` (faute de frappe) et double réponse en cas d'erreur. `EditBook.jsx` : appel
  `fetch('/api/books/…')` sans `base`, champs en anglais alors que l'API renvoie les colonnes françaises.
- Dates affichées décalées d'un jour (liste et détail des livres : `date_publication` renvoyée en `Date` JS puis en
  ISO UTC, voir le piège `mysql2` ci-dessus).
- `Login.jsx` / `Register.jsx` : liens `${base}/register` et `${base}/login` → avec `base = '/'` cela donne
  `//register`, une URL vers l'hôte « register » (lien cassé). La barre latérale, elle, fonctionne.
- `main.jsx` importe `index.css` (gabarit Vite) **après** `App` et donc après `style.css` : son
  `button { background-color: #f9f9f9 }` gagne, et les boutons existants (« Déconnexion », « Retour à la liste »)
  sont blanc sur blanc, presque invisibles. Les boutons de la fonctionnalité ont des sélecteurs plus précis
  (`styles/loans.css`). Correction de fin : retirer `index.css` et `App.css`, restes du gabarit Vite.
- Police Roboto déclarée dans `style.css` mais jamais chargée : le texte s'affichait en Arial. **Corrigé** en fin
  d'examen (feuille Google Fonts dans `client/index.html`), vérifié dans Chrome et WebKit.
- Mise en page non responsive : en-tête en `width: 100vw` + marges → défilement horizontal même sur ordinateur
  (1500 px pour 1440) ; au téléphone (400 px), barre latérale fixe et page d'environ 1000 px de large.
- `services/database.js` : connexion unique sans reconnexion → si la base redémarre, l'API reste cassée jusqu'à son
  propre redémarrage (constaté pendant les tests).
- `BookDetails.jsx` : la suppression ne fait qu'un `console.log`. `SideBar.jsx` : lien `/profile` vers une page qui
  n'existe pas (cahier 2.1 non fait). `GET /api/statistics` non protégée.
- `config/library.sql` : `utilisateurs.email` **non `UNIQUE`** → deux comptes peuvent partager un e-mail (pas de
  contrôle non plus dans `POST /register`), et la connexion prend le premier trouvé.
- `config/library.sql` : le livre 1 est `emprunté` sans emprunt correspondant (recalé par les données de démo de
  `config/loans.sql`) ; descriptions mal encodées ; `role` en `varchar` au lieu de l'ENUM du cahier ; `isbn` non
  unique.
- `router/books.js` `DELETE /:id` + `ON DELETE RESTRICT` (notre choix) : supprimer un livre qui a des emprunts
  provoque une erreur SQL 1451, et le `if (err) throw err` hérité **fait tomber le serveur**. Route en plus sans
  authentification : n'importe qui peut provoquer l'arrêt. Le bouton « Supprimer » du front ne fait qu'un
  `console.log`, donc la démo n'est pas exposée. Correction de fin : répondre 409 au lieu de `throw`, et protéger la
  route (admin).
- `package.json` : pas de script `start` (seulement `prod` avec `nodemon`) ; `bcrypt` 5.1.1 à vérifier sous Node 24
  (module natif).

## Points machine (2026-12-02)

- OK : Node 24.19 / npm 11.17, ports 3000, 5173, 5174 et 3306 libres, Docker 29, Chrome, Playwright (WebKit et
  Firefox), connecteur Canva, dépôt git avec remote.
- MySQL Homebrew inutilisable (`mysql@8.4` refuse le dossier de données créé par MySQL 9.5) → base locale dans Docker
  (B5).
- `bcrypt` 5.1.1 sous Node 24 / npm 11 : avertissement `allow-scripts`, mais le module natif fonctionne en local (hash
  testé) et sur Render (connexion en ligne réussie).
- `.gitignore` : voir « Correctifs bloquants » (B3).
- PDF du sujet exclus du dépôt public (`.git/info/exclude`).
- MCP Render non authentifié : à reconnecter avant le déploiement (L12).
