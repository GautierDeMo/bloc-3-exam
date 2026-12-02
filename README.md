# Librairie XYZ — gestion des emprunts et retours

Application de gestion de librairie (API Node.js / Express, front React / Vite, base MariaDB), à laquelle a été
ajoutée la gestion des emprunts : emprunter un livre disponible pour 30 jours au plus, voir l'historique de ses
emprunts, être averti d'un emprunt de plus de 30 jours, signaler un retour.

## Version en ligne

- Site : <https://bloc-3-exam.onrender.com>
- API : <https://bloc-3-exam-api.onrender.com/api/books>

Hébergement gratuit Render : l'API se met en veille après 15 minutes sans requête, le premier appel peut prendre
environ une minute. Détails dans [`docs/deploiement.md`](docs/deploiement.md).

## Comptes de démonstration

Mot de passe `azerty` pour les deux :

- `john@smith.com` : rôle administrateur
- `marc@lord.com` : rôle utilisateur, avec un emprunt de démonstration de plus de 30 jours (rappel affiché)

## Lancer le projet en local

Prérequis : Node.js et npm, Docker (pour la base), `curl` (pour les tests).

1. Base de données : MariaDB 11.8 dans Docker, créée avec `config/library.sql` puis `config/loans.sql` (tables et
   données de démonstration) au premier lancement.

   ```shell
   docker compose up -d
   ```

2. Dépendances, aux versions exactes des `package-lock.json` :

   ```shell
   npm ci
   cd client && npm ci && cd ..
   ```

3. L'API et le front, dans deux terminaux :

   ```shell
   node app.js
   ```

   ```shell
   cd client
   npm run dev
   ```

4. Ouvrir <http://localhost:5173>. Le serveur de Vite transmet les appels `/api` à l'API (port 3000) : aucune
   configuration à modifier.

Repartir des données de démonstration (efface les données locales) :

```shell
docker compose down -v && docker compose up -d
```

Puis relancer l'API : sa connexion à la base ne se rétablit pas seule.

## Tests

Avec la base et l'API lancées :

```shell
./tests/loans.api.test.sh
```

38 tests de l'API des emprunts et des contraintes de la base ; le script nettoie ce qu'il crée. Prérequis : `curl`,
`node`, `docker`. Procédure complète, avec les vérifications manuelles de l'interface :
[`docs/procedure-tests.md`](docs/procedure-tests.md).

## Documentation

- [`docs/exigences.md`](docs/exigences.md) : exigences du sujet, choix d'interprétation, failles connues du projet de
  départ
- [`docs/modelisation.md`](docs/modelisation.md) : architecture, cas d'utilisation, séquences
- [`docs/schema-bdd.md`](docs/schema-bdd.md) : schéma de la base
- [`docs/choix-composants.md`](docs/choix-composants.md) : choix technologiques
- [`docs/notes-techniques.md`](docs/notes-techniques.md) : atomicité, validation et format des dates
- [`docs/deploiement.md`](docs/deploiement.md) : mise en ligne
- `docs/MySQL.md` et `docs/FileZila.md` : documentation du projet fourni (serveur du formateur), non utilisée ici
