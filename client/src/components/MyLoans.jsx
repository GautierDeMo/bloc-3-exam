import React, { useCallback, useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { MAX_LOAN_DAYS, formatDate, notifyLoansChanged } from '../utils/dates'
import './../styles/loans.css'
const base = import.meta.env.VITE_BASE_URL || '/'

// "My loans" page: full history of the signed-in user, overdue banner, return of a book
const MyLoans = () => {
    const [loans, setLoans] = useState([])
    const [state, setState] = useState('loading') // loading | ready | signed-out | error
    const [confirmingId, setConfirmingId] = useState(null)
    const [message, setMessage] = useState('')
    const [error, setError] = useState('')

    const loadLoans = useCallback(() => {
        fetch(base + 'api/loans', { credentials: 'include' })
            .then(response => {
                if (response.status === 401 || response.status === 403) {
                    setState('signed-out')
                    return null
                }
                if (!response.ok) throw new Error('Loans request failed')
                return response.json()
            })
            .then(data => {
                if (!data) return
                setLoans(data)
                setState('ready')
            })
            .catch(() => setState('error'))
    }, [])

    useEffect(() => { loadLoans() }, [loadLoans])

    const handleReturn = async (loanId) => {
        setMessage('')
        setError('')
        try {
            const response = await fetch(`${base}api/loans/${loanId}/return`, {
                method: 'PATCH',
                credentials: 'include'
            })
            const data = await response.json().catch(() => ({}))
            if (response.ok) {
                setMessage('Retour enregistré, merci !')
                notifyLoansChanged()
                loadLoans()
            } else {
                setError(data.message || 'Une erreur est survenue. Veuillez réessayer.')
            }
        } catch {
            setError('Une erreur est survenue. Veuillez réessayer.')
        } finally {
            setConfirmingId(null)
        }
    }

    if (state === 'loading') return <div className="container"><p>Chargement…</p></div>
    if (state === 'signed-out') {
        return <div className="container"><p><Link to="/login">Connectez-vous</Link> pour voir vos emprunts.</p></div>
    }
    if (state === 'error') {
        return <div className="container"><p className="loan-error">Impossible de récupérer vos emprunts.</p></div>
    }

    const overdueLoans = loans.filter(loan => loan.overdue)

    return (
        <div className="container loans">
            <h2>Mes emprunts</h2>

            {overdueLoans.length > 0 && (
                <div className="loan-alert" role="alert">
                    <strong>Rappel :</strong> {overdueLoans.length === 1
                        ? `un emprunt dépasse ${MAX_LOAN_DAYS} jours`
                        : `${overdueLoans.length} emprunts dépassent ${MAX_LOAN_DAYS} jours`}
                    {' '}({overdueLoans.map(loan => `« ${loan.title.trim()} »`).join(', ')}). Merci de rapporter
                    {overdueLoans.length === 1 ? ' ce livre' : ' ces livres'} et de signaler le retour.
                </div>
            )}

            {message && <p className="loan-success" role="status">{message}</p>}
            {error && <p className="loan-error" role="alert">{error}</p>}

            {loans.length === 0 ? (
                <p>Vous n'avez encore emprunté aucun livre. <Link to="/books">Voir la liste des livres</Link></p>
            ) : (
                <div className="loans-table-wrapper">
                    <table className="loans-table">
                        <thead>
                            <tr>
                                <th>Livre</th>
                                <th>Emprunté le</th>
                                <th>Retour prévu le</th>
                                <th>Statut</th>
                                <th>Action</th>
                            </tr>
                        </thead>
                        <tbody>
                            {loans.map(loan => (
                                <tr key={loan.id} className={loan.overdue ? 'is-overdue' : undefined}>
                                    <td>
                                        <div className="loan-book">
                                            <img className="loan-cover" src={loan.photoUrl?.trim()} alt="" />
                                            <Link to={`/book/${loan.bookId}`}>{loan.title}</Link>
                                        </div>
                                    </td>
                                    <td>{formatDate(loan.loanDate)}</td>
                                    <td>{formatDate(loan.dueDate)}</td>
                                    <td>
                                        {loan.returnDate
                                            ? <span className="loan-badge loan-badge--returned">Rendu le {formatDate(loan.returnDate)}</span>
                                            : loan.overdue
                                                ? <span className="loan-badge loan-badge--overdue">En retard</span>
                                                : <span className="loan-badge loan-badge--open">En cours</span>}
                                    </td>
                                    <td>
                                        {!loan.returnDate && (confirmingId === loan.id ? (
                                            <div className="loan-actions">
                                                <span>Confirmer le retour ?</span>
                                                <button type="button" onClick={() => handleReturn(loan.id)}>Oui</button>
                                                <button type="button" className="button-secondary" onClick={() => setConfirmingId(null)}>Annuler</button>
                                            </div>
                                        ) : (
                                            <button type="button" onClick={() => setConfirmingId(loan.id)}>Signaler le retour</button>
                                        ))}
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                </div>
            )}
        </div>
    )
}

export default MyLoans
