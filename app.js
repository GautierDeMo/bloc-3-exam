const express = require('express')
const path = require('path')
const server = require('./server')

// Sub-path the app is mounted on ('' = domain root), and port given by the host (Render sets PORT)
const baseUrl = process.env.BASE_URL || ''
const PORT = process.env.PORT || 3000

const app = express()

app.use(`${baseUrl}/`,server)

app.get(`${baseUrl}/*`, (req, res) => {
  res.sendFile(path.join(__dirname, 'client/build', 'index.html'));
});
app.listen(PORT, () => {
    console.info(`server démarré sur le port ${PORT}`)
})