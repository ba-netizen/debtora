-- ============================================================
-- DEBTORA CZ — PostgreSQL Schema + Seed Data
-- Self-hosted version (no Supabase dependencies)
-- ============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ─── LISTINGS ──────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS listings (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title           VARCHAR(255) NOT NULL,
  type            VARCHAR(50)  NOT NULL CHECK (type IN ('debt','otc','property')),
  category        VARCHAR(100),
  price           NUMERIC(15,2),
  currency        VARCHAR(10)  DEFAULT 'CZK',
  location        VARCHAR(100),
  short_description TEXT,
  description     TEXT,
  contact_name    VARCHAR(100),
  contact_email   VARCHAR(150),
  contact_phone   VARCHAR(50),
  file_urls       JSONB        DEFAULT '[]'::jsonb,
  status          VARCHAR(20)  DEFAULT 'pending' CHECK (status IN ('pending','active','rejected','closed')),
  views           INTEGER      DEFAULT 0,
  created_at      TIMESTAMPTZ  DEFAULT NOW(),
  updated_at      TIMESTAMPTZ  DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_listings_status   ON listings(status);
CREATE INDEX IF NOT EXISTS idx_listings_type     ON listings(type);
CREATE INDEX IF NOT EXISTS idx_listings_created  ON listings(created_at DESC);

-- ─── USERS ─────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS users (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name         VARCHAR(150) NOT NULL,
  email        VARCHAR(150) UNIQUE NOT NULL,
  phone        VARCHAR(50),
  company      VARCHAR(150),
  account_type VARCHAR(50)  DEFAULT 'investor' CHECK (account_type IN ('investor','seller','broker','agency')),
  interests    JSONB        DEFAULT '[]'::jsonb,
  kyc_status   VARCHAR(20)  DEFAULT 'pending' CHECK (kyc_status IN ('pending','verified','rejected')),
  notes        TEXT,
  created_at   TIMESTAMPTZ  DEFAULT NOW(),
  updated_at   TIMESTAMPTZ  DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_email      ON users(email);
CREATE INDEX IF NOT EXISTS idx_users_kyc_status ON users(kyc_status);

-- ─── MESSAGES (Contact form) ────────────────────────────────────────
CREATE TABLE IF NOT EXISTS messages (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name       VARCHAR(150) NOT NULL,
  email      VARCHAR(150) NOT NULL,
  phone      VARCHAR(50),
  company    VARCHAR(150),
  type       VARCHAR(50)  DEFAULT 'general',
  message    TEXT         NOT NULL,
  is_read    BOOLEAN      DEFAULT false,
  created_at TIMESTAMPTZ  DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_messages_is_read  ON messages(is_read);
CREATE INDEX IF NOT EXISTS idx_messages_created  ON messages(created_at DESC);

-- ─── SEED DATA — Sample Listings ───────────────────────────────────
INSERT INTO listings (title, type, category, price, currency, location, short_description, description, contact_name, contact_email, status)
VALUES
  ('Retailové dluhové portfolio — 450 pohledávek',
   'debt', 'retail', 12500000, 'CZK', 'Praha',
   'Portfolio 450 spotřebitelských pohledávek z oblasti kreditních karet a spotřebitelských úvěrů. Průměrný věk pohledávky 18 měsíců, face value 25 mil. Kč.',
   'Kompletní dokumentace, due diligence balíček k dispozici po podpisu NDA. Pohledávky prošly prvotním vymáháním, vhodné pro specializované inkasní agentury nebo investory do distressed assets. Dlužníci fyzické osoby, ČR rezidenti.',
   'DEBTORA CZ', 'info@debtora.cz', 'active'),

  ('NPL Hypoteční portfolio — 12 nemovitostí',
   'debt', 'mortgage', 47000000, 'CZK', 'Středočeský kraj',
   '12 hypotečních úvěrů v selhání zajištěných nemovitostmi v Středočeském kraji. Face value 85 mil. Kč, nabízeno za 55 % FV.',
   'Portfolio zahrnuje rodinné domy, bytové jednotky a jeden komerční objekt. Všechny nemovitosti aktivně oceněny v Q3/2024. LTV v rozmezí 65–90 %. Zahájeno exekuční řízení u 8 z 12 případů.',
   'DEBTORA CZ', 'info@debtora.cz', 'active'),

  ('B2B pohledávky — stavební sektor',
   'debt', 'b2b', 3200000, 'CZK', 'Brno',
   'Soubor 8 B2B pohledávek vůči stavebním firmám. Face value 8,5 mil. Kč, promlčecí lhůta do 2026.',
   'Pohledávky vzniklé z nezaplacených faktur za stavební práce a materiál. Dlužníci jsou aktivní firmy v insolvenci nebo s exekucí. Součástí prodeje kompletní smluvní dokumentace.',
   'DEBTORA CZ', 'info@debtora.cz', 'active'),

  ('Exekuovaná nemovitost — byt 3+1 Praha 9',
   'property', 'residential', 4200000, 'CZK', 'Praha 9',
   'Byt 3+1, 78 m², Praha 9 – Letňany. Prodej v rámci exekučního řízení. Odhadní cena 6,5 mil. Kč.',
   'Byt ve 4. patře panelového domu s výtahem. Po dlužníkovi, nutná rekonstrukce. Exekutor připraven k prodeji, termín dražby Q1/2025. Možnost prohlídky po domluvě s exekutorským úřadem.',
   'DEBTORA CZ', 'info@debtora.cz', 'active'),

  ('Pink Sheet akcie — technologická firma',
   'otc', 'pink_sheet', 850000, 'CZK', 'Online',
   '250 000 ks akcií české technologické firmy obchodované na Pink Sheet trhu. Poslední transakce při ceně 4,20 Kč/ks.',
   'Firma vyvíjí SaaS řešení pro logistiku, 12 aktivních klientů, revenue Q3/2024: 2,8 mil. Kč. Akcie nejsou kotovány na regulovaném trhu. Prodej bloku 15 % podílu strategickým nebo finančním investorem.',
   'DEBTORA CZ', 'info@debtora.cz', 'active'),

  ('Nemovitost ve fire sale — komerční objekt Ostrava',
   'property', 'commercial', 8900000, 'CZK', 'Ostrava',
   'Komerční objekt 1 200 m², Ostrava-Poruba. Insolvence vlastníka, nutný rychlý prodej do 60 dnů.',
   'Přízemní komerční objekt na frekventované ulici. Aktuálně z 60 % pronajat (2 nájemníci). Roční nájemní výnos 840 tis. Kč. Prodej pod tržní cenu z důvodu insolvence. Tržní ocenění 13,5 mil. Kč.',
   'DEBTORA CZ', 'info@debtora.cz', 'active')
ON CONFLICT DO NOTHING;
