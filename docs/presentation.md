# Présentation — texte des slides

Brouillon versionné du support (20 min, puis 10 min de questions). Ordre du sujet : introduction, modélisation,
schéma de la base, choix technologiques, sécurité, tests, démonstration (captures et extraits de code), conclusion.
17 slides : les 15 pages du modèle, plus deux pages dupliquées (3 → 3 bis, 6 → 6 bis).

---

## 1. Titre (page 1)

**Gestion des emprunts et retours**
Librairie XYZ — Bloc 3, concevoir et développer une application sécurisée
Boutons : [Site en ligne](https://bloc-3-exam.onrender.com) · [Dépôt GitHub](https://github.com/GautierDeMo/bloc-3-exam)

---

## 2. Introduction (page 2)

**Pourquoi gérer les emprunts**
Sous-titre : un livre emprunté et jamais rendu est un livre perdu pour les autres lecteurs

- Savoir à tout moment quels livres sont disponibles
- Limiter chaque emprunt à 30 jours, pour que les livres circulent
- Rappeler automatiquement les retards au lecteur
- Donner à chacun l'historique de ses emprunts et ses dates de retour
- Ce qui est demandé : point 2.3 du cahier des charges, ajouté à l'application existante

---

## 3. Démonstration : emprunter (page 3)

**Démonstration : emprunter un livre**
[IMAGE : détail d'un livre disponible, formulaire avec la date à J+30] Choisir la date de retour (30 jours au plus)
[IMAGE : message « Livre emprunté, retour prévu le … »] Le livre passe à « emprunté »
Bouton : Site en ligne

---

## 3 bis. Démonstration : suivre et rendre (page 3 dupliquée)

**Démonstration : mes emprunts et le retour**
[IMAGE : « Mes emprunts » avec le bandeau de rappel et l'alerte de la barre latérale] Rappel au-delà de 30 jours
[IMAGE : confirmation « Confirmer le retour ? » puis « Rendu le … »] Retour déclaré à tout moment
Bouton : Site en ligne

---

## 4. Modélisation : architecture (page 4)

**Architecture**
[IMAGE : diagramme d'architecture]
- Le découpage du projet est gardé : front React, API Express, base de données ; la base passe de MySQL à MariaDB 11.8, le moteur de production
- L'emprunt s'ajoute comme un routeur derrière le middleware d'authentification existant
Logos : React, Express, MariaDB, Render — Bouton : docs/modelisation.md

---

## 5. Modélisation : interaction utilisateur (page 5)

**Cas d'utilisation**
[IMAGE : diagramme des cas d'utilisation]
Le visiteur consulte le catalogue. L'utilisateur connecté hérite de ses droits et peut emprunter, suivre ses
emprunts, rendre un livre et recevoir le rappel de retard.
Bouton : docs/modelisation.md

---

## 6. Modélisation : flux de données de l'emprunt (page 6)

**Séquence de l'emprunt**
Sous-titre : chaque refus arrête la requête avec son code HTTP
[IMAGE : diagramme de séquence de l'emprunt]

---

## 6 bis. Flux de données du retour (page 6 dupliquée, superposée au clic)

**Séquence du retour**
Sous-titre : une seule requête, atomique sans transaction
[IMAGE : séquence de l'emprunt en fond, séquence du retour par-dessus]

---

## 7. Choix technologiques (page 7)

**Choix technologiques**
Carte « Existant, gardé » :
- Express, mysql2, JWT en cookie httpOnly, bcrypt
- React et Vite
- Imposé par le projet et le cahier (3.1)

Carte « Ajouté » :
- Aucune nouvelle dépendance
- Table emprunts, routeur loans, 2 composants React
- MariaDB 11.8 en local (Docker) et en ligne

Bouton : docs/choix-composants.md

---

## 8. Schéma de la base (page 8)

**Schéma de la base de données**
[IMAGE : ERD livres, utilisateurs, emprunts]
- Table emprunts conforme au cahier (4.3)
- Clés étrangères RESTRICT : l'historique est conservé
- CHECK : 30 jours au plus, garanti par la base
- Retard calculé à la lecture, jamais stocké
Bouton : docs/schema-bdd.md

---

## 9. Sécurité (page 9)

**Implémentation de la sécurité**
- Confidentialité : chacun ne voit et ne rend que ses emprunts, l'identité vient du jeton
- Intégrité : un livre ne peut pas être emprunté deux fois, même en même temps
- Requêtes préparées, entrées validées, erreurs sans détail technique
- Secret JWT et accès à la base hors du code, base en TLS
[IMAGE : extrait de code, l'emprunt atomique] Légende : extrait de router/loans.js

---

## 10. Limites et failles connues (page 10)

**Limites et failles du projet de départ**
- Connexion unique à la base : pas de transaction, compensation si l'insertion échoue
- Inscription : le rôle est lu dans la requête (on peut s'inscrire admin)
- Routes des livres sans authentification
- Notées, comprises et laissées hors du périmètre demandé

---

## 11. Tests (page 11)

**Procédure de tests**
- Script automatisé en boîte noire : 38 tests, 38 réussis
- Deux utilisateurs : l'un ne peut pas toucher aux emprunts de l'autre
- Retard à 30 et 31 jours, emprunts simultanés, contraintes de la base
- Vérifications de l'interface dans Chrome et Safari (WebKit)
[IMAGE : sortie du script dans le terminal]
Bouton : docs/procedure-tests.md

---

## 12. Déploiement (page 12)

**Mise en ligne**
Boîtes : Front React (Render) → API Express (Render) → MariaDB (alwaysdata)
Légende : un seul domaine grâce à la réécriture /api, base en TLS, secrets dans les variables d'environnement

---

## 13. Sources (page 13)

**Sources**
Carte 1 : Dépôt GitHub — code, scripts SQL, tests
Carte 2 : Documentation — exigences, modélisation, schéma, tests, déploiement

---

## 14. Conclusion (page 14)

**Conclusion**
Phrase : une fonctionnalité complète, testée et en ligne
- Lire tout le sujet avant de coder, et tester ce qui est interdit autant que ce qui est permis
- Améliorations : rappel par e-mail et tâche planifiée, vue administrateur des emprunts
- Pool de connexions et vraie transaction
- Corriger les failles du projet de départ, tests unitaires et intégration continue

---

## 15. Merci (page 15)

**Merci**
Boutons : Site en ligne · Dépôt GitHub

---

## Questions probables

- **Pourquoi pas de transaction ?** `database.js` partage une connexion unique : une transaction engloberait les
  requêtes des autres utilisateurs. `UPDATE` conditionnel puis compensation ; amélioration : un pool.
- **Pourquoi le retour est-il atomique ?** Une seule requête `UPDATE … JOIN` modifie l'emprunt et le livre ensemble.
- **401 ou 403 ?** 401 : pas de cookie (non authentifié). 403 : jeton invalide ou expiré.
- **Pourquoi 404 quand on rend l'emprunt d'un autre ?** Ne pas révéler qu'il existe.
- **Requête préparée ou paramétrée ?** Les `?` de mysql2 : les valeurs sont envoyées à part de la requête, jamais
  collées dans le texte SQL.
- **Que se passe-t-il si on supprime un livre emprunté ?** Refus de la base (`RESTRICT`, erreur 1451) ; la route
  héritée fait alors `throw` et le serveur tombe : faille notée.
- **Pourquoi pas d'e-mail de rappel ?** Le sujet renvoie au 2.3, qui demande un message sur le compte ; l'e-mail
  demande un service SMTP et une tâche planifiée : amélioration.
- **ERD ou UML ?** Le schéma de la base est un ERD en notation « pattes de corbeau », pas de l'UML ; les séquences
  et les cas d'utilisation sont de l'UML ; le tout écrit en Mermaid, dans des fichiers Markdown.
- **Pourquoi ne pas avoir corrigé l'inscription admin ?** Hors du périmètre demandé, notée ; seul ce qui bloquait le
  fonctionnement ou mettait le site en ligne en danger a été corrigé (le secret JWT).
