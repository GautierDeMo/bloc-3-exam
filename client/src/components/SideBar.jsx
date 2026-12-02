import React, { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import './../styles/sidebar.css'
import './../styles/loans.css'
import { LOANS_CHANGED_EVENT, MAX_LOAN_DAYS } from '../utils/dates'
const base = import.meta.env.VITE_BASE_URL || '/'

const Sidebar = ({userT}) => {
    const [user, setUser] = useState(null);
    const [overdueCount, setOverdueCount] = useState(0);

    // Overdue reminder on the account: loans older than 30 days, refreshed after each borrow or return
    useEffect(() => {
        if (!user?.id) {
            setOverdueCount(0)
            return
        }
        const loadOverdue = () => fetch(base+'api/loans', { credentials: 'include' })
            .then(response => response.ok ? response.json() : [])
            .then(loans => setOverdueCount(loans.filter(loan => loan.overdue).length))
            .catch(() => setOverdueCount(0))
        loadOverdue()
        window.addEventListener(LOANS_CHANGED_EVENT, loadOverdue)
        return () => window.removeEventListener(LOANS_CHANGED_EVENT, loadOverdue)
    }, [user?.id])

    useEffect(() => {
        fetch(base+'api/session', {
            credentials: 'include'
        })
        .then(response => {
            if(response.status === 200) return response.json()
            else throw new Error("Account not found")
        })
        .then(data => {
            console.log(data)
            setUser(data.user)
        })
            .catch(() => setUser(null))
    }, [])
    useEffect(() => {
        console.log(userT)
        fetch(base+'api/session', {
            credentials: 'include'
        })
            .then(response => {
                if(response.status === 200) return response.json()
                else throw new Error("Account not found")
            })
            .then(data => setUser(data.user))
            .catch(error => setUser(null))
    }, [userT])

    const handleLogout = () => {
        fetch(base+'api/logout', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json'
            },
            credentials: 'include'
        })
            .then(() => {
                setUser(null);
                window.location.href = '/';
            })
    }

    return (
        <nav id="sidebar">
            <ul>
                {user?.role ? (
                    <>
                        <li>Bonjour {user.email}</li>
                        <li style={{textAlign: 'right'}}><i>{user.role}</i></li>
                        {overdueCount > 0 && (
                            <li className="sidebar-loan-alert" role="alert">
                                <Link to="/loans">
                                    {overdueCount === 1
                                        ? `1 emprunt dépasse ${MAX_LOAN_DAYS} jours`
                                        : `${overdueCount} emprunts dépassent ${MAX_LOAN_DAYS} jours`}
                                </Link>
                            </li>
                        )}
                        <li><Link to="/books">Voir la liste des livres</Link></li>
                        <li><Link to="/loans">Mes emprunts</Link></li>
                        <li><Link to="/profile">Mon profil</Link></li>
                        <li><button onClick={handleLogout}>Déconnexion</button></li>
                    </>
                ) : (
                    <>
                        <li><Link to="/login">Connexion</Link></li>
                        <li><Link to="/register">Inscription</Link></li>
                    </>
                )}
            </ul>
        </nav>
    )
}

export default Sidebar
