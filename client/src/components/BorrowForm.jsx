import React, { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { MAX_LOAN_DAYS, formatDate, notifyLoansChanged, todayPlusDays } from '../utils/dates'
import './../styles/loans.css'
const base = import.meta.env.VITE_BASE_URL || '/'

// Borrow form shown on a book page: only for a signed-in user and an available book
const BorrowForm = ({ bookId, status, onBorrowed }) => {
    const [user, setUser] = useState(null)
    const [sessionChecked, setSessionChecked] = useState(false)
    const [dueDate, setDueDate] = useState(todayPlusDays(MAX_LOAN_DAYS))
    const [error, setError] = useState('')
    const [borrowedUntil, setBorrowedUntil] = useState('')
    const [submitting, setSubmitting] = useState(false)

    useEffect(() => {
        fetch(base + 'api/session', { credentials: 'include' })
            .then(response => response.ok ? response.json() : null)
            .then(data => setUser(data?.user || null))
            .catch(() => setUser(null))
            .finally(() => setSessionChecked(true))
    }, [])

    const handleSubmit = async (e) => {
        e.preventDefault()
        setError('')
        setSubmitting(true)
        try {
            const response = await fetch(base + 'api/loans', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ bookId: Number(bookId), dueDate }),
                credentials: 'include'
            })
            const data = await response.json().catch(() => ({}))
            if (response.ok) {
                setBorrowedUntil(dueDate)
                notifyLoansChanged()
                onBorrowed?.()
            } else {
                setError(data.message || 'Une erreur est survenue. Veuillez réessayer.')
            }
        } catch {
            setError('Une erreur est survenue. Veuillez réessayer.')
        } finally {
            setSubmitting(false)
        }
    }

    if (!sessionChecked) return null

    if (borrowedUntil) {
        return (
            <div className="loan-box loan-box--success" role="status">
                <p>Livre emprunté, retour prévu le <strong>{formatDate(borrowedUntil)}</strong>.</p>
                <Link to="/loans">Voir mes emprunts</Link>
            </div>
        )
    }

    if (status !== 'disponible') {
        return <div className="loan-box"><p>Ce livre est actuellement emprunté.</p></div>
    }

    if (!user) {
        return (
            <div className="loan-box">
                <p>Ce livre est disponible. <Link to="/login">Connectez-vous</Link> pour l'emprunter.</p>
            </div>
        )
    }

    return (
        <form className="loan-box borrow-form" onSubmit={handleSubmit}>
            <label htmlFor="due-date">Date de retour prévue (au plus tard dans {MAX_LOAN_DAYS} jours)</label>
            <input
                id="due-date"
                type="date"
                value={dueDate}
                min={todayPlusDays(1)}
                max={todayPlusDays(MAX_LOAN_DAYS)}
                onChange={(e) => setDueDate(e.target.value)}
                required
            />
            <button type="submit" disabled={submitting}>
                {submitting ? 'Emprunt en cours…' : 'Emprunter ce livre'}
            </button>
            {error && <p className="loan-error" role="alert">{error}</p>}
        </form>
    )
}

export default BorrowForm
