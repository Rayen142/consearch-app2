const express = require('express');
const { Pool } = require('pg');
const client = require('prom-client');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const session = require('express-session');
const cors = require('cors');
const path = require('path');
require('dotenv').config();

const app = express();
const port = 3000;
const JWT_SECRET = process.env.JWT_SECRET || 'rahsia-kunci-jwt-anda';

// ==========================================
// 1. SETUP MONITORING (LO3 - OBSERVABILITY)
// ==========================================
// PENTING: Hanya satu deklarasi 'register' untuk mengelakkan error "redeclare"
const register = new client.Registry();
client.collectDefaultMetrics({ register });

// Metrik 1: Response Time & Error Rate (Histogram)
const httpRequestDuration = new client.Histogram({
    name: 'http_request_duration_seconds',
    help: 'Durasi permintaan HTTP dalam saat (untuk analisis p95)',
    labelNames: ['method', 'route', 'code'],
    buckets: [0.1, 0.5, 1, 2, 5], 
    registers: [register]
});

// Metrik 2: Latency Database (Diminta spesifik dalam PDF)
const dbQueryDuration = new client.Histogram({
    name: 'db_query_duration_seconds',
    help: 'Durasi query ke pangkalan data PostgreSQL',
    labelNames: ['query_type'],
    buckets: [0.001, 0.01, 0.1, 0.5, 1],
    registers: [register]
});

// Metrik 3: Tiket Terjual (Business Metric)
const ticketSoldCounter = new client.Counter({
    name: 'tickets_sold_total',
    help: 'Jumlah tiket yang berjaya terjual semasa simulasi',
    registers: [register]
});

// ==========================================
// 2. DATABASE & MIDDLEWARE
// ==========================================
const pool = new Pool({
    // 'db' adalah nama perkhidmatan dalam docker-compose.yml
    connectionString: process.env.DATABASE_URL || 'postgresql://user:password@db:5432/consearchdb'
});

app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(express.static('public'));
app.use(cors());

app.use(session({
    secret: process.env.SESSION_SECRET || 'rahsia-session',
    resave: false,
    saveUninitialized: false,
    cookie: { secure: false, httpOnly: true, maxAge: 24 * 60 * 60 * 1000 }
}));

// Middleware: Merekod Latency HTTP secara automatik
app.use((req, res, next) => {
    const end = httpRequestDuration.startTimer();
    res.on('finish', () => {
        // Jangan rekod metrik untuk fail statik (imej/css) agar grafik tidak kotor
        if (!req.path.includes('.') && !req.path.startsWith('/metrics')) {
            end({ method: req.method, route: req.path, code: res.statusCode });
        }
    });
    next();
});

// Middleware: Pengesahan Token JWT
const verifyToken = (req, res, next) => {
    const token = req.headers.authorization?.split(' ')[1];
    if (!token) return res.status(401).json({ error: 'Akses ditolak' });
    
    try {
        req.user = jwt.verify(token, JWT_SECRET);
        next();
    } catch (err) {
        return res.status(401).json({ error: 'Token tidak sah' });
    }
};

// ==========================================
// 3. LANGUAGE SUPPORT & TRANSLATIONS
// ==========================================
const translations = {
    en: {
        registerSuccess: 'Registration successful',
        loginSuccess: 'Login successful',
        userNotFound: 'User not found',
        incorrectPassword: 'Incorrect password',
        bookingSuccess: 'Booking successful',
        ticketsSoldOut: 'Tickets sold out',
        databaseBusy: 'Database is busy',
        accessDenied: 'Access denied',
        invalidToken: 'Invalid token',
        remainingStock: 'Remaining stock',
        welcome: 'Welcome back',
        eventNotFound: 'Event not found'
    },
    id: {
        registerSuccess: 'Pendaftaran berhasil',
        loginSuccess: 'Login berhasil',
        userNotFound: 'User tidak ditemukan',
        incorrectPassword: 'Password salah',
        bookingSuccess: 'Pemesanan berhasil',
        ticketsSoldOut: 'Tiket habis terjual',
        databaseBusy: 'Database sedang sibuk',
        accessDenied: 'Akses ditolak',
        invalidToken: 'Token tidak valid',
        remainingStock: 'Stok tersisa',
        welcome: 'Selamat datang kembali',
        eventNotFound: 'Event tidak ditemukan'
    }
};

function getTranslation(lang, key) {
    if (!translations[lang]) lang = 'en';
    return translations[lang][key] || translations['en'][key] || key;
}

// ==========================================
// 4. API AUTHENTICATION
// ==========================================
app.post('/api/auth/register', async (req, res) => {
    const { email, password, full_name } = req.body;
    const lang = req.query.lang || 'en';
    
    try {
        const password_hash = await bcrypt.hash(password, 10);
        await pool.query(
            'INSERT INTO users (email, password_hash, full_name) VALUES ($1, $2, $3)',
            [email, password_hash, full_name]
        );
        res.json({ 
            message: getTranslation(lang, 'registerSuccess'),
            lang: lang
        });
    } catch (err) { 
        res.status(500).json({ 
            error: getTranslation(lang, 'databaseBusy'),
            details: err.message
        }); 
    }
});

app.post('/api/auth/login', async (req, res) => {
    const { email, password } = req.body;
    const lang = req.query.lang || 'en';
    
    try {
        const result = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
        if (result.rows.length === 0) return res.status(401).json({ 
            error: getTranslation(lang, 'userNotFound'),
            lang: lang
        });
        
        const user = result.rows[0];
        const match = await bcrypt.compare(password, user.password_hash);
        if (!match) return res.status(401).json({ 
            error: getTranslation(lang, 'incorrectPassword'),
            lang: lang
        });
        
        const token = jwt.sign({ id: user.id, email: user.email }, JWT_SECRET, { expiresIn: '24h' });
        res.json({ 
            message: getTranslation(lang, 'loginSuccess'), 
            user: { full_name: user.full_name },
            welcome: getTranslation(lang, 'welcome'),
            token: token,
            lang: lang
        });
    } catch (err) { 
        res.status(500).json({ 
            error: getTranslation(lang, 'databaseBusy'),
            details: err.message,
            lang: lang
        }); 
    }
});

// ==========================================
// 5. API OPERASIONAL & MONITORING (LO3, LO4)
// ==========================================

// Endpoint untuk Prometheus (WAJIB ADA)
app.get('/metrics', async (req, res) => {
    res.setHeader('Content-Type', register.contentType);
    res.send(await register.metrics());
});

app.get('/api/events', async (req, res) => {
    const lang = req.query.lang || 'en';
    // Rekod Latency DB untuk Operasi SELECT
    const endDbTimer = dbQueryDuration.startTimer({ query_type: 'get_events' });
    try {
        const result = await pool.query('SELECT * FROM events ORDER BY id ASC');
        endDbTimer();
        res.json({ 
            events: result.rows,
            lang: lang
        });
    } catch (err) {
        endDbTimer();
        res.status(500).json({ 
            error: getTranslation(lang, 'databaseBusy'),
            details: err.message,
            lang: lang
        });
    }
});

app.post('/api/book/:id', verifyToken, async (req, res) => {
    const eventId = req.params.id;
    const lang = req.query.lang || 'en';
    
    // Rekod Latency DB untuk Operasi UPDATE (Titik Bottleneck Load Test)
    const endDbTimer = dbQueryDuration.startTimer({ query_type: 'update_stock' });
    
    try {
        const result = await pool.query(
            'UPDATE events SET stock = stock - 1 WHERE id = $1 AND stock > 0 RETURNING stock',
            [eventId]
        );
        endDbTimer();

        if (result.rows.length === 0) {
            return res.status(400).json({ 
                message: getTranslation(lang, 'ticketsSoldOut'),
                lang: lang
            });
        }

        ticketSoldCounter.inc(); 
        res.json({ 
            message: getTranslation(lang, 'bookingSuccess'),
            remaining_stock: result.rows[0].stock,
            remaining_stock_label: getTranslation(lang, 'remainingStock'),
            lang: lang
        });
    } catch (err) {
        endDbTimer();
        res.status(500).json({ 
            error: getTranslation(lang, 'databaseBusy'),
            details: err.message,
            lang: lang
        });
    }
});

// Menghala ke index.html jika route tidak ditemui (untuk SPA)
app.use((req, res) => {
    res.status(404).sendFile(path.join(__dirname, 'public', 'index.html'));
});

app.listen(port, () => {
    console.log(`Aplikasi Consearch berjalan di port ${port}`);
});