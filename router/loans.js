// Loans of the authenticated user: list, borrow, return.
// Mounted behind authenticateToken (server.js): req.user comes from the JWT cookie, never from the request body.
const express = require('express')
const router = express.Router()
// Promise wrapper around the same shared connection as the other routers (services/database.js is unchanged)
const db = require('./../services/database').promise()

const MAX_LOAN_DAYS = 30
const DATE_PATTERN = /^\d{4}-\d{2}-\d{2}$/
// CHECK constraint violation: MySQL 8 and MariaDB use different error numbers
const CHECK_VIOLATION_ERRNOS = [3819, 4025]

const isPositiveInteger = (value) => Number.isInteger(value) && value > 0

// True for a real calendar day written YYYY-MM-DD (rejects 2026-02-30)
function isCalendarDate(value) {
    if (typeof value !== 'string' || !DATE_PATTERN.test(value)) return false
    const [year, month, day] = value.split('-').map(Number)
    const date = new Date(Date.UTC(year, month - 1, day))
    return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day
}

// Generic answer: the error details stay in the server logs
function serverError(res, err) {
    console.error(err)
    res.status(500).json({ message: 'Erreur serveur, veuillez réessayer plus tard.' })
}

router

// Loan history of the current user, open loans first.
// Dates are formatted by SQL: mysql2 would turn a DATE into a JS Date at local midnight, i.e. the day before in UTC JSON.
.get('/', async (req, res) => {
    try {
        const sql = `
            SELECT e.id_emprunt AS id,
                e.id_livre AS bookId,
                l.titre AS title,
                l.photo_url AS photoUrl,
                DATE_FORMAT(e.date_emprunt, '%Y-%m-%d') AS loanDate,
                DATE_FORMAT(e.date_retour_prevue, '%Y-%m-%d') AS dueDate,
                DATE_FORMAT(e.date_retour_effective, '%Y-%m-%d') AS returnDate,
                (e.date_retour_effective IS NULL
            AND CURRENT_DATE > e.date_emprunt + INTERVAL ? DAY) AS overdue
            FROM emprunts e
            JOIN livres l ON l.id = e.id_livre
            WHERE e.id_utilisateur = ?
            ORDER BY (e.date_retour_effective IS NULL) DESC, e.date_emprunt DESC, e.id_emprunt DESC`
        const [rows] = await db.query(sql, [MAX_LOAN_DAYS, req.user.id])
        res.json(rows.map(row => ({ ...row, overdue: Boolean(row.overdue) })))
    } catch (err) {
        serverError(res, err)
    }
})

// Borrow an available book until the chosen due date (tomorrow at the earliest, 30 days at most).
.post('/', async (req, res) => {
    const bookId = Number(req.body?.bookId)
    const dueDate = req.body?.dueDate

    if (!isPositiveInteger(bookId)) {
        return res.status(400).json({ message: 'Livre invalide.' })
    }
    if (!isCalendarDate(dueDate)) {
        return res.status(400).json({ message: 'Date de retour invalide (format attendu : AAAA-MM-JJ).' })
    }

    try {
        // Compared with the database clock, the same one that sets date_emprunt
        const [[range]] = await db.query(
            'SELECT (CAST(? AS DATE) > CURRENT_DATE AND CAST(? AS DATE) <= CURRENT_DATE + INTERVAL ? DAY) AS valid',
            [dueDate, dueDate, MAX_LOAN_DAYS]
        )
        if (!range.valid) {
            return res.status(400).json({ message: `La date de retour doit être comprise entre demain et ${MAX_LOAN_DAYS} jours.` })
        }

        // Step 1: reserve the book. Atomic: among concurrent requests, only one can switch it from 'disponible'.
        const [reserved] = await db.query(
            "UPDATE livres SET statut = 'emprunté' WHERE id = ? AND statut = 'disponible'",
            [bookId]
        )
        if (reserved.affectedRows === 0) {
            const [books] = await db.query('SELECT id FROM livres WHERE id = ?', [bookId])
            return books.length === 0
                ? res.status(404).json({ message: 'Livre introuvable.' })
                : res.status(409).json({ message: "Ce livre n'est pas disponible." })
        }

        // Step 2: record the loan. If it fails, release the book (compensation: no transaction on the shared connection).
        try {
            const [created] = await db.query(
                'INSERT INTO emprunts (id_utilisateur, id_livre, date_retour_prevue) VALUES (?, ?, ?)',
                [req.user.id, bookId, dueDate]
            )
            res.status(201).json({
                message: 'Livre emprunté.',
                loan: { id: created.insertId, bookId, dueDate }
            })
        } catch (insertErr) {
            await db.query("UPDATE livres SET statut = 'disponible' WHERE id = ?", [bookId])
            if (CHECK_VIOLATION_ERRNOS.includes(insertErr.errno)) {
                return res.status(400).json({ message: `La date de retour doit être comprise entre demain et ${MAX_LOAN_DAYS} jours.` })
            }
            throw insertErr
        }
    } catch (err) {
        serverError(res, err)
    }
})

// Declare the return of one of the user's open loans. One statement updates the loan and the book together.
.patch('/:id/return', async (req, res) => {
    const loanId = Number(req.params.id)
    if (!isPositiveInteger(loanId)) {
        return res.status(400).json({ message: 'Emprunt invalide.' })
    }

    try {
        const sql = `
            UPDATE emprunts e
            JOIN livres l ON l.id = e.id_livre
            SET e.date_retour_effective = CURRENT_DATE, l.statut = 'disponible'
            WHERE e.id_emprunt = ? AND e.id_utilisateur = ? AND e.date_retour_effective IS NULL`
        const [result] = await db.query(sql, [loanId, req.user.id])
        // Same answer for unknown, someone else's or already returned: nothing is disclosed about other users' loans
        if (result.affectedRows === 0) {
            return res.status(404).json({ message: 'Emprunt introuvable ou déjà rendu.' })
        }
        res.json({ message: 'Retour enregistré.' })
    } catch (err) {
        serverError(res, err)
    }
})

module.exports = router
