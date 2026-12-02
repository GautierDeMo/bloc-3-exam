# Déploiement

## Ce qui tourne où

| Partie | Hébergeur | Adresse |
| --- | --- | --- |
| Front (React construit par Vite) | Render, Static Site `bloc-3-exam` | <https://bloc-3-exam.onrender.com> |
| API (Node.js / Express) | Render, Web Service `bloc-3-exam-api` (Frankfurt, offre gratuite) | <https://bloc-3-exam-api.onrender.com> |
| Base de données | alwaysdata, MariaDB 11.8, connexion TLS obligatoire | `mysql-heimr.alwaysdata.net`, base `heimr_exam_bloc3` |

Le front et l'API sont vus par le navigateur sous **un seul domaine** : le Static Site réécrit `/api/*` vers l'API.
Pas de CORS à ouvrir, et le cookie de session est propriétaire (posé sur le domaine du front).

## Commandes

| Partie | Build | Démarrage / publication |
| --- | --- | --- |
| API (racine du dépôt) | `npm ci` | `npm start` (`node app.js`) ; contrôle de santé sur `/api/books` |
| Front (racine du dépôt) | `cd client/ && npm ci && npm run build` | publication du dossier `webpub` (sortie de Vite) |

Réécritures du Static Site, dans cet ordre :

1. `/api/*` → `https://bloc-3-exam-api.onrender.com/api/*` (Rewrite)
2. `/*` → `/index.html` (Rewrite, routes côté client)

## Variables d'environnement

Noms et rôles seulement ; les valeurs sont dans l'onglet *Environment* du service Render.

| Variable | Partie | Moment | Rôle |
| --- | --- | --- | --- |
| `DB_HOST`, `DB_PORT` | API | exécution | Adresse de la base alwaysdata |
| `DB_USER`, `DB_NAME` | API | exécution | Utilisateur et base dédiés (droits sur cette base seulement) |
| `DB_PASSWORD` | API | exécution | Mot de passe de la base (secret) |
| `DB_SSL` | API | exécution | `true` : connexion TLS avec vérification du certificat |
| `JWT_SECRET` | API | exécution | Clé de signature des jetons de session (secret, généré par Render) |
| `PORT` | API | exécution | Fourni par Render |
| `VITE_BASE_URL` | Front | build | Non définie : le code retombe sur `/`, ce que la réécriture `/api` attend |

Sans ces variables, l'API garde les valeurs locales (base Docker sur `localhost`), ce qui permet de la lancer en local
sans configuration.

## Redéployer

- **Base (alwaysdata)** : scripts importés une fois depuis le poste, avec le client `mysql` 8.4 en TLS vérifié :
  `config/library.sql` sans ses lignes `CREATE DATABASE`, `CREATE USER`, `GRANT` et `USE` (la base et l'utilisateur
  sont créés par alwaysdata), puis `config/loans.sql`. Rejouer `loans.sql` remet les emprunts à l'état de démo.
- **API (Render)** : déploiement manuel (*Auto-Deploy* désactivé) : *Manual Deploy → Deploy latest commit*. Les
  modifications de `client/`, `docs/` et `tests/` sont ignorées par les filtres de build.
- **Front (Render)** : déploiement manuel, de la même façon.

## Limites connues

- **Render (offre gratuite)** : l'API se met en veille après 15 minutes sans requête ; le premier appel suivant prend
  environ une minute.
- **API** : connexion unique à la base, sans reconnexion (projet de départ). Si alwaysdata coupe une connexion
  inactive, l'API s'arrête et Render la redémarre.
- **alwaysdata** : clé d'API restreinte à l'adresse IP de la box du poste de travail ; l'import des scripts se fait
  depuis ce poste.
