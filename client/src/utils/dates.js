// Dates are handled as 'YYYY-MM-DD' strings, as sent by the loans API:
// no Date object round trip, so no time zone shift.

export const MAX_LOAN_DAYS = 30

const pad = (number) => String(number).padStart(2, '0')

// 'YYYY-MM-DD' -> 'DD/MM/YYYY'
export function formatDate(isoDate) {
    if (!isoDate) return ''
    const [year, month, day] = isoDate.split('-')
    return `${day}/${month}/${year}`
}

// Local date in `days` days, as 'YYYY-MM-DD' (bounds and default value of the due date field)
export function todayPlusDays(days) {
    const date = new Date()
    date.setDate(date.getDate() + days)
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
}

// Lets the sidebar refresh its overdue alert after a borrow or a return
export const LOANS_CHANGED_EVENT = 'loans-changed'
export const notifyLoansChanged = () => window.dispatchEvent(new Event(LOANS_CHANGED_EVENT))
