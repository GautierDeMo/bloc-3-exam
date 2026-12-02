const mysql = require('mysql2')

// Connection settings come from the environment in production (Render); the defaults keep the local setup working.
// DB_SSL=true turns on verified TLS, required by the production database (alwaysdata).
const db = mysql.createConnection({
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT) || 3306,
    user: process.env.DB_USER || 'libr',
    password: process.env.DB_PASSWORD || 'NIEN97BF21OZEFJOZEO',
    database: process.env.DB_NAME || 'library',
    ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: true } : undefined
})

db.connect((err) => {
    if (err) {
        throw err
    }
    console.log('Database Connected !')
})

module.exports = db
