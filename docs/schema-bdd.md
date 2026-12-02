# Schéma de la base de données — emprunts et retours

Tables concernées par l'emprunt et le retour d'un livre. La table **ajoutée** (`emprunts`) est en violet ; `livres` et
`utilisateurs` existent déjà (`config/library.sql`) et sont reprises telles quelles, pour montrer les relations.

```mermaid
erDiagram
    utilisateurs ||--o{ emprunts : "effectue"
    livres ||--o{ emprunts : "concerne"

    utilisateurs {
        int id PK "AUTO_INCREMENT"
        varchar(255) nom "NOT NULL"
        varchar(255) prenom "NOT NULL"
        varchar(255) email "NOT NULL"
        varchar(255) mot_de_passe "NOT NULL, hash bcrypt"
        timestamp date_inscription "DEFAULT CURRENT_TIMESTAMP"
        varchar(50) role "NOT NULL, DEFAULT utilisateur"
    }

    livres {
        int id PK "AUTO_INCREMENT"
        varchar(255) titre "NOT NULL"
        varchar(255) auteur "NOT NULL"
        date date_publication "NOT NULL"
        varchar(13) isbn "NOT NULL"
        text description "NOT NULL"
        enum statut "disponible | emprunté, NOT NULL, DEFAULT disponible"
        varchar(255) photo_url "NOT NULL"
    }

    emprunts {
        int id_emprunt PK "AUTO_INCREMENT"
        int id_utilisateur FK "NOT NULL, ON DELETE RESTRICT"
        int id_livre FK "NOT NULL, ON DELETE RESTRICT"
        date date_emprunt "NOT NULL, DEFAULT CURRENT_DATE"
        date date_retour_prevue "NOT NULL, CHECK après date_emprunt et au plus +30 jours"
        date date_retour_effective "NULL tant que non rendu, CHECK au plus tôt date_emprunt"
    }

    emprunts:::added
    classDef added fill:#ddd6fe,stroke:#5b21b6,color:#1f1f1f
```

Lecture des liens (notation « pattes de corbeau ») : un utilisateur effectue **zéro, un ou plusieurs** emprunts ; un
emprunt est effectué par **exactement un** utilisateur (clé étrangère `NOT NULL`). Idem côté livre : un livre est
concerné par zéro, un ou plusieurs emprunts au fil du temps, mais par **au plus un emprunt en cours** (garanti par le
statut du livre, voir plus bas).

## Justification des contraintes

- **Colonnes, noms et types** : demandés par le sujet (cahier des charges, 4.3). `INT` signé comme `livres.id` et
  `utilisateurs.id` : une clé étrangère exige exactement le même type que la colonne référencée.
- **`id_utilisateur` et `id_livre` `NOT NULL` + clés étrangères** : un emprunt sans emprunteur ou sans livre n'a pas
  de sens ; la base refuse un id inconnu (intégrité référentielle). InnoDB crée automatiquement un index sur chaque
  colonne de clé étrangère, utile pour « mes emprunts » (`WHERE id_utilisateur = ?`).
- **`ON DELETE RESTRICT` (utilisateur)** : supprimer un utilisateur qui a des emprunts est refusé. L'historique des
  emprunts est conservé, et on ne peut pas faire disparaître un emprunteur qui a encore un livre. Aucune route de
  suppression d'utilisateur n'existe aujourd'hui.
- **`ON DELETE RESTRICT` (livre)** : supprimer un livre qui a des emprunts est refusé : un livre emprunté ne peut pas
  disparaître du catalogue, et l'historique reste complet.
- **Conséquence pratique de `RESTRICT`** : la base renvoie l'erreur 1451 (« Cannot delete or update a parent row »).
  La route héritée `DELETE /api/books/:id` fait `if (err) throw err` : l'erreur fait tomber le serveur Node au lieu
  de répondre « impossible, ce livre a des emprunts » (409). Ce n'est pas `RESTRICT` qui est en cause mais la gestion
  d'erreur héritée (faille notée dans `docs/exigences.md`). Avec `CASCADE`, le serveur ne tomberait pas, mais
  l'historique disparaîtrait sans prévenir.
- **`date_emprunt` `DEFAULT (CURRENT_DATE)`** : la date est posée par la base, jamais envoyée par le client, qui ne
  peut donc pas antidater un emprunt.
- **`CHECK` sur `date_retour_prevue`** (strictement après `date_emprunt`, au plus `date_emprunt` + 30 jours) : la
  règle des 30 jours du sujet est garantie par la base elle-même, en plus de la validation de l'API (défense en
  profondeur).
- **`date_retour_effective` nullable** : demandé par le sujet (`NULL` = pas encore rendu). `CHECK` : un retour ne peut
  pas précéder l'emprunt.
- **Un seul emprunt en cours par livre** : assuré par la colonne existante `livres.statut`, passée à `emprunté` par un
  `UPDATE … WHERE id = ? AND statut = 'disponible'` dont on contrôle le nombre de lignes modifiées, dans la même
  transaction que l'`INSERT` (exigence C5). Deux demandes simultanées : une seule modifie la ligne, l'autre est refusée.
- **Retard (> 30 jours)** : calculé à la lecture (`date_retour_effective IS NULL AND CURRENT_DATE > date_emprunt +
  INTERVAL 30 DAY`), pas stocké : aucune tâche planifiée, aucune donnée qui se périme.
- **Nommage des contraintes** (`fk_emprunts_utilisateur`, `chk_emprunts_retour_prevue`, …) : messages d'erreur lisibles
  au lieu de `emprunts_chk_1`.

## Script et vérification

Le SQL est dans `config/loans.sql`, à importer après `config/library.sql`. Il a été rejoué dans des bases jetables
MySQL 8.0 et MariaDB 11.8 ; chaque contrainte a été testée une fois :

| Essai | MySQL 8.0 | MariaDB 11.8 |
| --- | --- | --- |
| Emprunt à J+30, date d'emprunt posée par la base | accepté | accepté |
| Retour prévu à J+31, ou le jour même | refusé, erreur 3819 `chk_emprunts_retour_prevue` | refusé, erreur 4025 |
| Retour effectif avant l'emprunt | refusé, erreur 3819 `chk_emprunts_retour_effective` | refusé, erreur 4025 |
| Utilisateur ou livre inconnu | refusé, erreur 1452 | refusé, erreur 1452 |
| Supprimer un livre ou un utilisateur qui a des emprunts | refusé, erreur 1451 | refusé, erreur 1451 |
| `UPDATE … WHERE statut = 'disponible'` sur un livre déjà emprunté | 0 ligne modifiée | 0 ligne modifiée |

Les codes d'erreur des `CHECK` diffèrent selon le moteur (3819 contre 4025) : l'API valide les dates avant
l'insertion et ne s'appuie pas sur ces codes.

## Moteurs

Local : MariaDB 11.8 dans Docker (`docker-compose.yml`). Production : MariaDB 11.8.9 (alwaysdata). Même moteur des
deux côtés. Moteur de
stockage InnoDB, jeu de caractères `utf8mb4` / `utf8mb4_general_ci` comme les tables existantes.
