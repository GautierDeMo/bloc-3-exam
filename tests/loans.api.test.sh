#!/usr/bin/env bash
# Black-box tests of the loans API (borrow, list, overdue, return), plus the database constraints.
#
# Usage: ./tests/loans.api.test.sh
# Needs: curl, node, docker, the API running (node app.js) and the database container (docker compose up -d).
#
# Variables (optional):
#   API_URL       API base URL (default http://localhost:3000). Local hosts only, unless ALLOW_REMOTE=1.
#   DB_CONTAINER  database container (default bloc3_library_db), DB_NAME (default library), DB_USER (default libr)
#   DB_PASSWORD   database password; read from services/database.js when not set
#
# The script creates two users (A and B), works on an available book, and deletes everything it created at the end,
# even after a failure.

# Stop on any undefined variable instead of silently using an empty string (catches typos in variable names)
set -u

API_URL="${API_URL:-http://localhost:3000}"
DB_CONTAINER="${DB_CONTAINER:-bloc3_library_db}"
DB_NAME="${DB_NAME:-library}"
DB_USER="${DB_USER:-libr}"

# Work from the repository root, wherever the script is called from ($0 = path of this script, tests/..)
cd "$(dirname "$0")/.." || exit 2

# Local password: on the line containing "password:" in services/database.js, keep only the text between the quotes
DB_PASSWORD="${DB_PASSWORD:-$(sed -n "/password:/s/.*'\(.*\)'.*/\1/p" services/database.js)}"

# Never run against a remote server by mistake: the script writes data
case "$API_URL" in
    http://localhost:* | http://127.0.0.1:*)
        # local host: nothing to do
        ;;
    *)
        if [ "${ALLOW_REMOTE:-}" != "1" ]; then
            echo "Refusing to run against $API_URL (set ALLOW_REMOTE=1 to force)."
            exit 2
        fi
        ;;
esac

# ANSI colour codes, only when the output is a terminal ([ -t 1 ]), so a log file has no escape characters
if [ -t 1 ]; then
    GREEN=$'\e[32m'
    RED=$'\e[31m'
    BOLD=$'\e[1m'
    RESET=$'\e[0m'
else
    GREEN=''
    RED=''
    BOLD=''
    RESET=''
fi

WORK_DIR="$(mktemp -d)"
RUN_ID="$(date +%s)$$"
EMAIL_A="loan-a-$RUN_ID@test.fr"
EMAIL_B="loan-b-$RUN_ID@test.fr"
PASSWORD_TEST="Test-$RUN_ID"
PASSED=0
FAILED=0
# Names of the failed tests, listed again in the final summary
FAILED_NAMES=()

# ---------- helpers ----------

# section <title>: bold separator line before each group of tests
section() {
    printf '\n%s━━━━━━━━━━━━━━━━━━━━ %s ━━━━━━━━━━━━━━━━━━━━%s\n' "$BOLD" "$1" "$RESET"
}

# check <name> <expected> <actual>: one result line, counts it, remembers the name of a failed test
check() {
    local dots
    dots=$(printf '%*s' $((52 - ${#1})) '' | tr ' ' '.')
    if [ "$2" = "$3" ]; then
        PASSED=$((PASSED + 1))
        printf '  %s %s %s✅ PASS%s\n' "$1" "$dots" "$GREEN" "$RESET"
    else
        FAILED=$((FAILED + 1))
        FAILED_NAMES+=("$1")
        printf '  %s %s %s❌ FAIL%s  expected %s, got %s\n' "$1" "$dots" "$RED" "$RESET" "$2" "$3"
    fi
}

# req <method> <path> <cookie jar or -> [json body]: sends the request, sets STATUS (HTTP code) and BODY
# The cookie jar is the file where curl keeps the session cookie, like a browser; "-" means no cookie (visitor).
req() {
    local method=$1 path=$2 jar=$3 body=${4:-}
    local args=(-s -o "$WORK_DIR/body" -w '%{http_code}' -X "$method" -H 'Content-Type: application/json')
    if [ "$jar" != "-" ]; then
        args+=(-b "$jar" -c "$jar")
    fi
    if [ -n "$body" ]; then
        args+=(-d "$body")
    fi
    STATUS=$(curl "${args[@]}" "$API_URL$path")
    BODY=$(cat "$WORK_DIR/body")
}

# json <javascript expression on d>: parses BODY with node and prints the value of the expression
json() {
    printf '%s' "$BODY" | node -e "
        let input = '';
        process.stdin.on('data', chunk => input += chunk).on('end', () => {
            const d = JSON.parse(input);
            const result = ($1);
            console.log(result === undefined ? '' : result);
        });"
}

# JSON request bodies, built with printf so the quotes stay readable
# register_body <first name> <email>
register_body() {
    printf '{"name": "Test", "prenom": "%s", "email": "%s", "password": "%s"}' "$1" "$2" "$PASSWORD_TEST"
}
# credentials_body <email>
credentials_body() {
    printf '{"email": "%s", "password": "%s"}' "$1" "$PASSWORD_TEST"
}
# borrow_body <bookId, as JSON> <dueDate> [extra JSON fields]
borrow_body() {
    printf '{"bookId": %s, "dueDate": "%s"%s}' "$1" "$2" "${3:+, $3}"
}

# sql <query>: runs it in the database container, raw output (no headers, tab separated)
sql() {
    docker exec -e MYSQL_PWD="$DB_PASSWORD" "$DB_CONTAINER" mariadb -u "$DB_USER" -N -B "$DB_NAME" -e "$1" 2>&1
}

# day_in <N>: date in N days, from the database clock (the one the API compares with)
day_in() {
    sql "SELECT CURRENT_DATE + INTERVAL $1 DAY"
}

# Runs on any exit (success, failure, early stop): removes what the script created
cleanup() {
    local test_users="'$EMAIL_A', '$EMAIL_B'"
    sql "
        -- 1. Loans of the test users, before the users themselves (the foreign key is RESTRICT)
        DELETE e
        FROM emprunts e
        JOIN utilisateurs u ON u.id = e.id_utilisateur
        WHERE u.email IN ($test_users);

        -- 2. The test users
        DELETE FROM utilisateurs
        WHERE email IN ($test_users);

        -- 3. Status of the book used by the tests, back in line with its open loans (0 = no book chosen yet)
        UPDATE livres l
        SET statut = IF(
            EXISTS (SELECT 1 FROM emprunts e WHERE e.id_livre = l.id AND e.date_retour_effective IS NULL),
            'emprunté',
            'disponible'
        )
        WHERE l.id = ${BOOK:-0};
    " >/dev/null
    rm -rf "$WORK_DIR"
}
trap cleanup EXIT

# ---------- setup ----------

section "🔧 Setup"
if ! curl -s -o /dev/null "$API_URL/api/books"; then
    echo "${RED}API not reachable at $API_URL${RESET}"
    exit 2
fi
if [ "$(sql 'SELECT 1')" != "1" ]; then
    echo "${RED}Database not reachable in $DB_CONTAINER${RESET}"
    exit 2
fi

req POST /api/users/register - "$(register_body A "$EMAIL_A")"
check "Register user A" 200 "$STATUS"
req POST /api/users/register - "$(register_body B "$EMAIL_B")"
check "Register user B" 200 "$STATUS"
JAR_A="$WORK_DIR/a.jar"
JAR_B="$WORK_DIR/b.jar"
req POST /api/users/login "$JAR_A" "$(credentials_body "$EMAIL_A")"
check "Log in user A" 200 "$STATUS"
req POST /api/users/login "$JAR_B" "$(credentials_body "$EMAIL_B")"
check "Log in user B" 200 "$STATUS"
req GET /api/session "$JAR_A"
USER_A=$(json 'd.user.id')
req GET /api/session "$JAR_B"
USER_B=$(json 'd.user.id')

req GET /api/books -
BOOK=$(json "(d.find(b => b.statut === 'disponible') || {}).id")
BORROWED_BOOK=$(json "(d.find(b => b.statut !== 'disponible') || {}).id")
if [ -z "$BOOK" ] || [ -z "$BORROWED_BOOK" ]; then
    echo "${RED}Need one available and one borrowed book (load config/loans.sql)${RESET}"
    exit 2
fi
echo "  users A=$USER_A B=$USER_B, available book $BOOK, borrowed book $BORROWED_BOOK"

# ---------- authentication ----------

section "🔒 Authentication"
req GET /api/loans -
check "List loans without cookie (expect 401)" 401 "$STATUS"
req POST /api/loans - "$(borrow_body "$BOOK" "$(day_in 10)")"
check "Borrow without cookie (expect 401)" 401 "$STATUS"
# Cookie jar written by hand (Netscape format, tab separated): domain, subdomains, path, secure, expiry, name, value
printf '%s\n' "localhost	FALSE	/	FALSE	0	token	forged.jwt.value" > "$WORK_DIR/forged.jar"
req GET /api/loans "$WORK_DIR/forged.jar"
check "Forged token (expect 403)" 403 "$STATUS"

# ---------- borrow: invalid input ----------

section "🚫 Borrow: invalid input"
req POST /api/loans "$JAR_A" "$(borrow_body '"abc"' "$(day_in 10)")"
check "Book id not a number (expect 400)" 400 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "$BOOK" 2026-02-30)"
check "Due date 2026-02-30 (expect 400)" 400 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "$BOOK" "$(day_in 0)")"
check "Due date today (expect 400)" 400 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "$BOOK" "$(day_in 31)")"
check "Due date in 31 days (expect 400)" 400 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body 999999 "$(day_in 10)")"
check "Unknown book (expect 404)" 404 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "$BORROWED_BOOK" "$(day_in 10)")"
check "Book already borrowed (expect 409)" 409 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "\"$BOOK OR 1=1\"" "$(day_in 10)")"
check "SQL injection in book id (expect 400)" 400 "$STATUS"
req POST /api/loans "$JAR_A" "$(borrow_body "$BOOK" "2026-12-31' OR '1'='1")"
check "SQL injection in due date (expect 400)" 400 "$STATUS"
check "Book still available after the refusals" "disponible" "$(sql "SELECT statut FROM livres WHERE id = $BOOK")"

# ---------- borrow: nominal ----------

section "📚 Borrow"
DUE=$(day_in 30)
# The body tries to borrow on behalf of user B: the API must use the token's user (A)
req POST /api/loans "$JAR_A" "$(borrow_body "$BOOK" "$DUE" "\"userId\": $USER_B, \"id_utilisateur\": $USER_B")"
check "A borrows the book for 30 days (expect 201)" 201 "$STATUS"
LOAN=$(json 'd.loan.id')
check "Loan recorded for A, not for the user in the body" "$USER_A" "$(sql "SELECT id_utilisateur FROM emprunts WHERE id_emprunt = $LOAN")"
check "Loan date set by the database (today)" "$(day_in 0)" "$(sql "SELECT date_emprunt FROM emprunts WHERE id_emprunt = $LOAN")"
check "Book status is now emprunté" "emprunté" "$(sql "SELECT statut FROM livres WHERE id = $BOOK")"
req GET /api/loans "$JAR_A"
check "A's list shows the loan with its due date" "$DUE" "$(json "(d.find(l => l.id === $LOAN) || {}).dueDate")"
req POST /api/loans "$JAR_B" "$(borrow_body "$BOOK" "$(day_in 5)")"
check "B borrows the same book (expect 409)" 409 "$STATUS"

# ---------- isolation between users ----------

section "👥 Isolation between users"
req GET /api/loans "$JAR_B"
check "B's list does not show A's loan" "false" "$(json "d.some(l => l.id === $LOAN)")"
req PATCH "/api/loans/$LOAN/return" "$JAR_B"
check "B returns A's loan (expect 404)" 404 "$STATUS"
check "A's loan is still open" "NULL" "$(sql "SELECT IFNULL(date_retour_effective, 'NULL') FROM emprunts WHERE id_emprunt = $LOAN")"

# ---------- overdue reminder ----------

section "⏰ Overdue reminder (more than 30 days)"
# The loan is backdated directly in the database: nobody can wait 30 days (the CHECK constraint stays satisfied)
sql "UPDATE emprunts SET date_emprunt = CURRENT_DATE - INTERVAL 30 DAY, date_retour_prevue = CURRENT_DATE WHERE id_emprunt = $LOAN" >/dev/null
req GET /api/loans "$JAR_A"
check "Loan started 30 days ago: not overdue" "false" "$(json "(d.find(l => l.id === $LOAN) || {}).overdue")"
sql "UPDATE emprunts SET date_emprunt = CURRENT_DATE - INTERVAL 31 DAY, date_retour_prevue = CURRENT_DATE - INTERVAL 1 DAY WHERE id_emprunt = $LOAN" >/dev/null
req GET /api/loans "$JAR_A"
check "Loan started 31 days ago: overdue" "true" "$(json "(d.find(l => l.id === $LOAN) || {}).overdue")"

# ---------- return ----------

section "↩️  Return"
req PATCH /api/loans/abc/return "$JAR_A"
check "Loan id not a number (expect 400)" 400 "$STATUS"
req PATCH "/api/loans/$LOAN/return" "$JAR_A"
check "A returns the overdue book (expect 200)" 200 "$STATUS"
check "Return date recorded (today)" "$(day_in 0)" "$(sql "SELECT date_retour_effective FROM emprunts WHERE id_emprunt = $LOAN")"
check "Book status is disponible again" "disponible" "$(sql "SELECT statut FROM livres WHERE id = $BOOK")"
req GET /api/loans "$JAR_A"
check "A's history keeps the loan with its return date" "$(day_in 0)" "$(json "(d.find(l => l.id === $LOAN) || {}).returnDate")"
req PATCH "/api/loans/$LOAN/return" "$JAR_A"
check "Return it a second time (expect 404)" 404 "$STATUS"

# ---------- concurrency ----------

section "⚡ Concurrency"
# Two requests sent at the same time (& = in the background), then wait for both
BODY_C="$(borrow_body "$BOOK" "$(day_in 7)")"
curl -s -o /dev/null -w '%{http_code}' -b "$JAR_A" -H 'Content-Type: application/json' -d "$BODY_C" "$API_URL/api/loans" > "$WORK_DIR/c1" &
curl -s -o /dev/null -w '%{http_code}' -b "$JAR_B" -H 'Content-Type: application/json' -d "$BODY_C" "$API_URL/api/loans" > "$WORK_DIR/c2" &
wait
# Sorted, so the result does not depend on which request arrived first
check "Two borrows at once: one 201 and one 409" "201 409" "$(printf '%s\n%s\n' "$(cat "$WORK_DIR/c1")" "$(cat "$WORK_DIR/c2")" | sort | tr '\n' ' ' | sed 's/ $//')"
check "Only one open loan on the book" "1" "$(sql "SELECT COUNT(*) FROM emprunts WHERE id_livre = $BOOK AND date_retour_effective IS NULL")"

# ---------- database constraints ----------

section "🗄️  Database constraints"
# Direct statements, without the API: the error message must name the constraint that refused them
check "Direct insert with a 31-day loan is refused (CHECK)" "refused" \
    "$(sql "INSERT INTO emprunts (id_utilisateur, id_livre, date_retour_prevue) VALUES ($USER_A, $BOOK, CURRENT_DATE + INTERVAL 31 DAY)" | grep -q -i 'chk_emprunts_retour_prevue' && echo refused || echo accepted)"
check "Insert with an unknown user is refused (FK)" "refused" \
    "$(sql "INSERT INTO emprunts (id_utilisateur, id_livre, date_retour_prevue) VALUES (999999, $BOOK, CURRENT_DATE + INTERVAL 5 DAY)" | grep -q 'fk_emprunts_utilisateur' && echo refused || echo accepted)"
check "Deleting a book that has loans is refused (RESTRICT)" "refused" \
    "$(sql "DELETE FROM livres WHERE id = $BOOK" | grep -q 'fk_emprunts_livre' && echo refused || echo accepted)"

# ---------- summary ----------

TOTAL=$((PASSED + FAILED))
echo
if [ "$FAILED" -eq 0 ]; then
    printf '%s🎉 %d/%d passed%s\n' "$GREEN" "$PASSED" "$TOTAL" "$RESET"
else
    printf '%s💥 %d failed%s (%d/%d passed)\n' "$RED" "$FAILED" "$RESET" "$PASSED" "$TOTAL"
    for name in "${FAILED_NAMES[@]}"; do
        printf '   - %s\n' "$name"
    done
    exit 1
fi
