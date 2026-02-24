'use strict';

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { Pool } = require('pg');
const jwt = require('jsonwebtoken');
const multer = require('multer');
const Minio = require('minio');
const { v4: uuidv4 } = require('uuid');
const crypto = require('crypto');

const app = express();
const PORT = process.env.PORT || 3000;

// ─── Database ──────────────────────────────────────────────────────
const db = new Pool({ connectionString: process.env.DATABASE_URL });

// ─── MinIO ─────────────────────────────────────────────────────────
const minioClient = new Minio.Client({
  endPoint: process.env.MINIO_ENDPOINT || 'minio',
  port: parseInt(process.env.MINIO_PORT || '9000'),
  useSSL: false,
  accessKey: process.env.MINIO_ACCESS_KEY,
  secretKey: process.env.MINIO_SECRET_KEY,
});
const BUCKET = process.env.MINIO_BUCKET || 'debtora-files';

// Ensure bucket exists on startup
async function ensureBucket() {
  try {
    const exists = await minioClient.bucketExists(BUCKET);
    if (!exists) {
      await minioClient.makeBucket(BUCKET, 'eu-central-1');
      // Set bucket policy for public read on files
      const policy = JSON.stringify({
        Version: '2012-10-17',
        Statement: [{
          Effect: 'Allow',
          Principal: { AWS: ['*'] },
          Action: ['s3:GetObject'],
          Resource: [`arn:aws:s3:::${BUCKET}/*`],
        }],
      });
      await minioClient.setBucketPolicy(BUCKET, policy);
    }
    console.log(`✓ MinIO bucket "${BUCKET}" ready`);
  } catch (err) {
    console.error('MinIO bucket setup failed:', err.message);
  }
}

// ─── Middleware ─────────────────────────────────────────────────────
app.use(helmet({ contentSecurityPolicy: false }));
app.use(cors({ origin: process.env.CORS_ORIGIN || '*' }));
app.use(express.json({ limit: '2mb' }));
app.use(express.urlencoded({ extended: true }));

// Rate limiting
const limiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 100 });
const strictLimiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 20 });
app.use('/api/', limiter);
app.use('/api/admin', strictLimiter);

// File upload (memory storage → stream to MinIO)
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024 }, // 10MB
  fileFilter: (req, file, cb) => {
    const allowed = ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'];
    cb(null, allowed.includes(file.mimetype));
  },
});

// ─── Auth Middleware ───────────────────────────────────────────────
function requireAdmin(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth || !auth.startsWith('Bearer ')) return res.status(401).json({ error: 'Unauthorized' });
  try {
    const payload = jwt.verify(auth.slice(7), process.env.JWT_SECRET);
    req.admin = payload;
    next();
  } catch {
    res.status(401).json({ error: 'Invalid or expired token' });
  }
}

// ─── Helper ────────────────────────────────────────────────────────
function sha256(str) {
  return crypto.createHash('sha256').update(str).digest('hex');
}

// ─── Health ────────────────────────────────────────────────────────
app.get('/api/health', (req, res) => res.json({ status: 'ok' }));

// ════════════════════════════════════════════════════════════════════
// ADMIN AUTH
// ════════════════════════════════════════════════════════════════════

app.post('/api/admin/login', strictLimiter, (req, res) => {
  const { password } = req.body;
  if (!password) return res.status(400).json({ error: 'Password required' });

  const hash = sha256(password);
  const storedHash = process.env.ADMIN_PASSWORD_HASH;

  if (hash !== storedHash) {
    return res.status(401).json({ success: false, error: 'Nesprávné heslo' });
  }

  const token = jwt.sign({ role: 'admin', username: 'admin' }, process.env.JWT_SECRET, { expiresIn: '8h' });
  res.json({ success: true, token });
});

// ════════════════════════════════════════════════════════════════════
// LISTINGS (Inzeráty)
// ════════════════════════════════════════════════════════════════════

// GET /api/listings — public list (active only)
app.get('/api/listings', async (req, res) => {
  try {
    const { type, category, minPrice, maxPrice, search, limit = 20, offset = 0 } = req.query;
    let query = `SELECT id, title, type, category, price, currency, location, status,
                        short_description, created_at, views
                 FROM listings WHERE status = 'active'`;
    const params = [];
    let i = 1;

    if (type) { query += ` AND type = $${i++}`; params.push(type); }
    if (category) { query += ` AND category = $${i++}`; params.push(category); }
    if (minPrice) { query += ` AND price >= $${i++}`; params.push(Number(minPrice)); }
    if (maxPrice) { query += ` AND price <= $${i++}`; params.push(Number(maxPrice)); }
    if (search) {
      query += ` AND (title ILIKE $${i} OR short_description ILIKE $${i})`;
      params.push(`%${search}%`); i++;
    }

    query += ` ORDER BY created_at DESC LIMIT $${i++} OFFSET $${i++}`;
    params.push(Number(limit), Number(offset));

    const result = await db.query(query, params);
    // Count
    const countRes = await db.query(`SELECT COUNT(*) FROM listings WHERE status='active'`);
    res.json({ listings: result.rows, total: parseInt(countRes.rows[0].count) });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /api/listings/:id — single listing (public)
app.get('/api/listings/:id', async (req, res) => {
  try {
    const result = await db.query(
      `UPDATE listings SET views = views + 1 WHERE id = $1 AND status = 'active'
       RETURNING *`,
      [req.params.id]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Not found' });
    res.json(result.rows[0]);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/listings — create listing (authenticated users)
app.post('/api/listings', upload.array('files', 10), async (req, res) => {
  try {
    const data = req.body;
    const id = uuidv4();
    const fileUrls = [];

    // Upload files to MinIO
    for (const file of (req.files || [])) {
      const ext = file.originalname.split('.').pop();
      const key = `listings/${id}/${uuidv4()}.${ext}`;
      await minioClient.putObject(BUCKET, key, file.buffer, file.size, { 'Content-Type': file.mimetype });
      fileUrls.push(`/api/files/${key}`);
    }

    const result = await db.query(
      `INSERT INTO listings (id, title, type, category, price, currency, location,
                             short_description, description, contact_name, contact_email,
                             contact_phone, file_urls, status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'pending')
       RETURNING id, title, status, created_at`,
      [id, data.title, data.type, data.category, data.price || null, data.currency || 'CZK',
       data.location, data.short_description, data.description,
       data.contact_name, data.contact_email, data.contact_phone,
       JSON.stringify(fileUrls)]
    );

    res.status(201).json({ success: true, listing: result.rows[0],
      message: 'Inzerát byl přijat ke zpracování. Po ověření bude zveřejněn.' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ─── Admin: all listings ───────────────────────────────────────────
app.get('/api/admin/listings', requireAdmin, async (req, res) => {
  try {
    const { status } = req.query;
    let query = 'SELECT * FROM listings';
    const params = [];
    if (status) { query += ' WHERE status = $1'; params.push(status); }
    query += ' ORDER BY created_at DESC';
    const result = await db.query(query, params);
    res.json({ listings: result.rows });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ─── Admin: update listing status ──────────────────────────────────
app.patch('/api/admin/listings/:id', requireAdmin, async (req, res) => {
  try {
    const { status } = req.body;
    if (!['active', 'pending', 'rejected', 'closed'].includes(status)) {
      return res.status(400).json({ error: 'Invalid status' });
    }
    const result = await db.query(
      'UPDATE listings SET status=$1, updated_at=NOW() WHERE id=$2 RETURNING *',
      [status, req.params.id]
    );
    if (!result.rows.length) return res.status(404).json({ error: 'Not found' });
    res.json({ success: true, listing: result.rows[0] });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ─── Admin: delete listing ─────────────────────────────────────────
app.delete('/api/admin/listings/:id', requireAdmin, async (req, res) => {
  try {
    await db.query('DELETE FROM listings WHERE id=$1', [req.params.id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ════════════════════════════════════════════════════════════════════
// USERS (Registrace)
// ════════════════════════════════════════════════════════════════════

app.post('/api/users/register', async (req, res) => {
  try {
    const { name, email, phone, company, account_type, interests } = req.body;
    if (!name || !email) return res.status(400).json({ error: 'Jméno a e-mail jsou povinné' });

    // Check duplicate email
    const exists = await db.query('SELECT id FROM users WHERE email=$1', [email]);
    if (exists.rows.length) return res.status(409).json({ error: 'Tento e-mail je již registrován' });

    const id = uuidv4();
    await db.query(
      `INSERT INTO users (id, name, email, phone, company, account_type, interests, kyc_status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,'pending')`,
      [id, name, email, phone || null, company || null, account_type || 'investor',
       JSON.stringify(interests || [])]
    );

    res.status(201).json({ success: true, message: 'Registrace proběhla úspěšně. Budeme vás kontaktovat pro dokončení ověření.' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/admin/users', requireAdmin, async (req, res) => {
  try {
    const result = await db.query('SELECT * FROM users ORDER BY created_at DESC');
    res.json({ users: result.rows });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.patch('/api/admin/users/:id', requireAdmin, async (req, res) => {
  try {
    const { kyc_status } = req.body;
    if (!['pending', 'verified', 'rejected'].includes(kyc_status)) {
      return res.status(400).json({ error: 'Invalid kyc_status' });
    }
    const result = await db.query(
      'UPDATE users SET kyc_status=$1, updated_at=NOW() WHERE id=$2 RETURNING *',
      [kyc_status, req.params.id]
    );
    res.json({ success: true, user: result.rows[0] });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ════════════════════════════════════════════════════════════════════
// MESSAGES (Kontakt)
// ════════════════════════════════════════════════════════════════════

app.post('/api/contact', async (req, res) => {
  try {
    const { name, email, phone, company, type, message } = req.body;
    if (!name || !email || !message) return res.status(400).json({ error: 'Vyplňte povinná pole' });

    const id = uuidv4();
    await db.query(
      `INSERT INTO messages (id, name, email, phone, company, type, message)
       VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [id, name, email, phone || null, company || null, type || 'general', message]
    );

    res.status(201).json({ success: true, message: 'Zpráva byla odeslána. Ozveme se do 48 hodin.' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/admin/messages', requireAdmin, async (req, res) => {
  try {
    const result = await db.query('SELECT * FROM messages ORDER BY created_at DESC');
    res.json({ messages: result.rows });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.patch('/api/admin/messages/:id/read', requireAdmin, async (req, res) => {
  try {
    await db.query('UPDATE messages SET is_read=true WHERE id=$1', [req.params.id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ════════════════════════════════════════════════════════════════════
// FILES (MinIO proxy)
// ════════════════════════════════════════════════════════════════════

app.get('/api/files/*', async (req, res) => {
  try {
    const key = req.params[0];
    const stream = await minioClient.getObject(BUCKET, key);
    stream.pipe(res);
  } catch {
    res.status(404).json({ error: 'File not found' });
  }
});

// ════════════════════════════════════════════════════════════════════
// ADMIN DASHBOARD STATS
// ════════════════════════════════════════════════════════════════════

app.get('/api/admin/stats', requireAdmin, async (req, res) => {
  try {
    const [listings, users, messages, pending] = await Promise.all([
      db.query("SELECT COUNT(*) FROM listings WHERE status='active'"),
      db.query('SELECT COUNT(*) FROM users'),
      db.query('SELECT COUNT(*) FROM messages WHERE is_read=false'),
      db.query("SELECT COUNT(*) FROM listings WHERE status='pending'"),
    ]);
    res.json({
      active_listings: parseInt(listings.rows[0].count),
      total_users: parseInt(users.rows[0].count),
      unread_messages: parseInt(messages.rows[0].count),
      pending_listings: parseInt(pending.rows[0].count),
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ─── Start ─────────────────────────────────────────────────────────
app.listen(PORT, async () => {
  console.log(`✓ DEBTORA API running on port ${PORT}`);
  await ensureBucket();
});
