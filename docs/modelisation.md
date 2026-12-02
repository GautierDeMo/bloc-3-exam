# Modélisation — emprunts et retours

Trois diagrammes, tirés du code du dépôt : l'architecture de toute l'application, puis l'interaction utilisateur et
le flux de données de la fonctionnalité ajoutée. En violet : ce qui a été ajouté pour les emprunts.

## 1. Architecture

L'application garde l'architecture du projet de départ : un front React (Vite), une API Express et une base
MariaDB. L'emprunt s'y insère comme un routeur de plus, branché derrière le middleware d'authentification existant.
En local, le proxy de Vite transmet `/api` à l'API (même origine pour le navigateur) ; en production, Express sert
aussi le front construit (`webpub/`). Base locale dans Docker, base de production chez alwaysdata, même moteur.

```mermaid
flowchart TB
    subgraph client["Navigateur : front React 18"]
        pages["Pages existantes<br/>BookList, BookDetails,<br/>Login, Register, SideBar"]
        loansUI["BorrowForm (détail d'un livre)<br/>MyLoans (/loans)<br/>alerte de retard dans SideBar"]
    end

    proxy["Proxy Vite /api<br/>(développement)"]

    subgraph api["API Node.js : Express 4"]
        app["app.js<br/>port PORT ou 3000"]
        mw["server.js<br/>bodyParser, cors, cookieParser<br/>/api/session, /api/logout"]
        books["/api/books<br/>router/books.js"]
        users["/api/users<br/>router/users.js<br/>connexion : cookie JWT httpOnly"]
        auth["authenticateToken<br/>(existant, réutilisé)<br/>vérifie le JWT du cookie"]
        loans["/api/loans<br/>router/loans.js<br/>GET, POST, PATCH :id/return"]
        conn["services/database.js<br/>mysql2, connexion unique"]
    end

    subgraph db["MariaDB 11.8"]
        tables[("livres<br/>utilisateurs")]
        emprunts[("emprunts")]
    end

    pages -->|"fetch + cookie"| proxy
    loansUI -->|"fetch + cookie"| proxy
    proxy --> app --> mw
    mw --> books
    mw --> users
    mw -->|"/api/loans"| auth --> loans
    books --> conn
    users --> conn
    loans --> conn
    conn --> tables
    conn --> emprunts
    emprunts -.->|"clés étrangères"| tables

    classDef added fill:#7c3aed,color:#fff,stroke:#5b21b6
    class loansUI,loans,emprunts added
```

## 2. Cas d'utilisation

Ce que chaque acteur peut faire avec la fonctionnalité. L'utilisateur connecté hérite des cas du visiteur ; un
administrateur est un utilisateur connecté et emprunte de la même façon.

```mermaid
flowchart TB
    visiteur(["Visiteur"])
    connecte(["Utilisateur connecté"])
    connecte -.->|"hérite de"| visiteur

    subgraph systeme["Librairie XYZ : emprunts et retours"]
        uc1("Consulter la liste<br/>et le détail des livres")
        uc2("Se connecter")
        uc3("Emprunter un livre disponible<br/>en choisissant la date de retour<br/>(30 jours au plus)")
        uc4("Voir tous ses emprunts<br/>et les dates de retour prévues")
        uc5("Signaler le retour d'un livre,<br/>à tout moment")
        uc6("Être averti d'un emprunt<br/>de plus de 30 jours")
    end

    visiteur --- uc1
    visiteur --- uc2
    connecte --- uc3
    connecte --- uc4
    connecte --- uc5
    connecte --- uc6

    classDef added fill:#7c3aed,color:#fff,stroke:#5b21b6
    class uc3,uc4,uc5,uc6 added
```

## 3. Séquence de l'emprunt

Le flux de données de `POST /api/loans`. Chaque bloc `break [condition]` se lit « si la condition est vraie, on
exécute le bloc puis la requête s'arrête » ; la condition porte sur l'étape juste avant le bloc. L'utilisateur est
toujours lu dans le jeton, jamais dans le corps de la requête. Une erreur SQL imprévue renvoie 500 avec un message
générique, sans détail technique.

```mermaid
sequenceDiagram
    autonumber
    actor U as Utilisateur
    participant F as BorrowForm (React)
    participant S as Express (app.js → server.js)
    participant A as authenticateToken (server.js)
    participant R as router/loans.js
    participant D as MariaDB

    U->>F: choisit la date de retour, clique « Emprunter ce livre »
    F->>S: POST /api/loans { bookId, dueDate } + cookie token
    S->>A: cookieParser a lu le cookie, route /api/loans
    break pas de cookie
        A-->>F: 401
    end
    break jeton invalide ou expiré
        A-->>F: 403
    end
    A->>R: req.user = { id, email, role }
    R->>R: bookId entier positif ? dueDate jour réel AAAA-MM-JJ ?
    break une des deux vérifications (7) échoue
        R-->>F: 400
    end
    R->>D: dueDate entre demain et +30 jours ? (CURRENT_DATE de la base)
    break la base répond non (9)
        R-->>F: 400
    end
    R->>D: UPDATE livres SET statut = 'emprunté' WHERE id = ? AND statut = 'disponible'
    break l'UPDATE (11) n'a modifié aucune ligne
        R->>D: SELECT id FROM livres WHERE id = ?
        R-->>F: 404 livre introuvable, ou 409 livre déjà emprunté
    end
    R->>D: INSERT INTO emprunts (id_utilisateur, id_livre, date_retour_prevue)
    break l'INSERT (14) a échoué
        R->>D: UPDATE livres SET statut = 'disponible' (compensation)
        R-->>F: 400 (contrainte CHECK) ou 500
    end
    R-->>F: 201 { message, loan }
    F-->>U: « Livre emprunté, retour prévu le … », alerte de la barre latérale rafraîchie
```

L'`UPDATE` conditionnel est le verrou : si deux personnes empruntent le même livre au même instant, une seule requête
modifie la ligne, l'autre reçoit 409 (testé). Pas de transaction : `database.js` partage une connexion unique entre
toutes les requêtes ; si l'`INSERT` échoue, le livre est remis à `disponible`.

### Retour d'un livre

`PATCH /api/loans/:id/return` tient en une seule requête, qui modifie l'emprunt et le livre ensemble : elle est
atomique sans transaction.

```mermaid
sequenceDiagram
    autonumber
    actor U as Utilisateur
    participant F as MyLoans (React)
    participant R as router/loans.js
    participant D as MariaDB

    U->>F: « Signaler le retour », puis « Oui »
    F->>R: PATCH /api/loans/:id/return + cookie (401 / 403 comme pour l'emprunt)
    break l'id de l'URL n'est pas un entier positif
        R-->>F: 400
    end
    R->>D: UPDATE emprunts JOIN livres<br/>date_retour_effective = CURRENT_DATE, statut = 'disponible'<br/>si l'emprunt est à req.user.id et pas encore rendu
    break l'UPDATE (4) n'a modifié aucune ligne : inconnu, emprunt d'un autre ou déjà rendu
        R-->>F: 404, même réponse dans les trois cas
    end
    R-->>F: 200
    F->>R: GET /api/loans (liste et alerte rafraîchies)
```

## Vocabulaire

Diagrammes écrits en **Mermaid**, un langage texte, dans un fichier Markdown du dépôt rendu par GitHub.
L'architecture est un **schéma de blocs libre**, sans notation standard (le plus proche : la vue « conteneurs » du
modèle C4). Les cas d'utilisation reprennent la **notation UML** autant que Mermaid le permet (pas de type natif).
Les séquences sont des **diagrammes de séquence UML**. Le schéma de la base, un ERD, est dans `docs/schema-bdd.md`.
