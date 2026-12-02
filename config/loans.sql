-- Loans ("emprunts") table and demo data.
-- Import after config/library.sql, into the same database:
--   mysql -u <user> -p <database> < ./config/loans.sql
-- Replayable locally: it drops the loans and resets every book status. Never replay it on real data.

SET NAMES utf8mb4;

DROP TABLE IF EXISTS `emprunts`;

CREATE TABLE `emprunts` (
  `id_emprunt` int NOT NULL AUTO_INCREMENT,
  `id_utilisateur` int NOT NULL,
  `id_livre` int NOT NULL,
  `date_emprunt` date NOT NULL DEFAULT (CURRENT_DATE),
  `date_retour_prevue` date NOT NULL,
  `date_retour_effective` date NULL DEFAULT NULL,
  PRIMARY KEY (`id_emprunt`),
  CONSTRAINT `fk_emprunts_utilisateur` FOREIGN KEY (`id_utilisateur`)
    REFERENCES `utilisateurs` (`id`) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT `fk_emprunts_livre` FOREIGN KEY (`id_livre`)
    REFERENCES `livres` (`id`) ON DELETE RESTRICT ON UPDATE RESTRICT,
  -- A loan lasts at least one day and at most 30 days.
  CONSTRAINT `chk_emprunts_retour_prevue` CHECK (
    `date_retour_prevue` > `date_emprunt`
    AND `date_retour_prevue` <= `date_emprunt` + INTERVAL 30 DAY
  ),
  -- A book cannot be returned before it was borrowed.
  CONSTRAINT `chk_emprunts_retour_effective` CHECK (
    `date_retour_effective` IS NULL OR `date_retour_effective` >= `date_emprunt`
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Demo data, with dates relative to the import day.
-- Book 1 is already "emprunté" in library.sql: give it a matching loan, overdue (started 40 days ago),
-- so the overdue message shows right away for marc@lord.com (id 2).
-- Book 4 has a returned loan, so the history is not empty.
INSERT INTO `emprunts` (`id_utilisateur`, `id_livre`, `date_emprunt`, `date_retour_prevue`, `date_retour_effective`) VALUES
(2, 1, CURRENT_DATE - INTERVAL 40 DAY, CURRENT_DATE - INTERVAL 10 DAY, NULL),
(2, 4, CURRENT_DATE - INTERVAL 20 DAY, CURRENT_DATE - INTERVAL 6 DAY, CURRENT_DATE - INTERVAL 8 DAY);

-- Keep book statuses consistent with the open loans.
UPDATE `livres` SET `statut` = 'disponible';
UPDATE `livres` SET `statut` = 'emprunté'
WHERE `id` IN (SELECT `id_livre` FROM `emprunts` WHERE `date_retour_effective` IS NULL);
