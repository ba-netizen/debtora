-- ============================================================
-- DEBTORA CZ — PostgreSQL Schema + Seed Data
-- Self-hosted version (no Supabase dependencies)
-- ============================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ─── LISTINGS ──────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS listings (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title             VARCHAR(255) NOT NULL,
  type              VARCHAR(10)  NOT NULL CHECK (type IN ('sale','buy')),
  category          VARCHAR(100) DEFAULT 'pohledavky',
  price             NUMERIC(15,2),
  currency          VARCHAR(10)  DEFAULT 'CZK',
  location          VARCHAR(100),
  short_description TEXT,
  description       TEXT,
  contact_name      VARCHAR(100),
  contact_email     VARCHAR(150),
  contact_phone     VARCHAR(50),
  file_urls         JSONB        DEFAULT '[]'::jsonb,
  status            VARCHAR(20)  DEFAULT 'pending' CHECK (status IN ('pending','active','rejected','closed')),
  views             INTEGER      DEFAULT 0,
  created_at        TIMESTAMPTZ  DEFAULT NOW(),
  updated_at        TIMESTAMPTZ  DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_listings_status   ON listings(status);
CREATE INDEX IF NOT EXISTS idx_listings_type     ON listings(type);
CREATE INDEX IF NOT EXISTS idx_listings_category ON listings(category);
CREATE INDEX IF NOT EXISTS idx_listings_created  ON listings(created_at DESC);

-- ─── USERS ─────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS users (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name         VARCHAR(150) NOT NULL,
  email        VARCHAR(150) UNIQUE NOT NULL,
  phone        VARCHAR(50),
  company      VARCHAR(150),
  account_type VARCHAR(50)  DEFAULT 'investor'
               CHECK (account_type IN ('investor','seller','both','advisor')),
  interests    JSONB        DEFAULT '[]'::jsonb,
  kyc_status   VARCHAR(20)  DEFAULT 'pending'
               CHECK (kyc_status IN ('pending','verified','rejected')),
  notes        TEXT,
  created_at   TIMESTAMPTZ  DEFAULT NOW(),
  updated_at   TIMESTAMPTZ  DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_email      ON users(email);
CREATE INDEX IF NOT EXISTS idx_users_kyc_status ON users(kyc_status);

-- ─── MESSAGES ────────────────────────────────────────────────────────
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

-- ─── SEED DATA ───────────────────────────────────────────────────────
INSERT INTO listings (title, type, category, price, currency, location, short_description, description, contact_name, contact_email, status)
VALUES
  ('Retailové dluhové portfolio — 450 pohledávek',
   'sale','pohledavky',12500000,'CZK','Praha',
   'Portfolio 450 spotřebitelských pohledávek. Face value 25 mil. Kč, průměrný věk 18 měsíců.',
   'Kompletní dokumentace a due diligence balíček k dispozici po podpisu NDA. Pohledávky prošly prvotním vymáháním, vhodné pro inkasní agentury nebo investory do distressed assets.',
   'DEBTORA CZ','info@debtora.cz','active'),

  ('NPL Hypoteční portfolio — 12 nemovitostí',
   'sale','pohledavky',47000000,'CZK','Středočeský kraj',
   '12 hypotečních úvěrů v selhání zajištěných nemovitostmi. Face value 85 mil. Kč, nabízeno za 55 % FV.',
   'Portfolio zahrnuje rodinné domy, byty a jeden komerční objekt. Všechny nemovitosti oceněny v Q3/2024. LTV 65–90 %. Exekuční řízení zahájeno u 8 z 12 případů.',
   'DEBTORA CZ','info@debtora.cz','active'),

  ('B2B pohledávky — stavební sektor',
   'sale','pohledavky',3200000,'CZK','Brno',
   'Soubor 8 B2B pohledávek vůči stavebním firmám. Face value 8,5 mil. Kč, promlčení do 2026.',
   'Pohledávky ze nezaplacených faktur za stavební práce. Dlužníci v insolvenci nebo exekuci. Součástí kompletní smluvní dokumentace.',
   'DEBTORA CZ','info@debtora.cz','active'),

  ('Exekuovaný byt 3+1 Praha 9',
   'sale','nemovitosti',4200000,'CZK','Praha 9',
   'Byt 3+1, 78 m², Praha 9 – Letňany. Prodej v rámci exekuce. Odhadní cena 6,5 mil. Kč.',
   'Byt ve 4. patře panelového domu s výtahem. Po dlužníkovi, nutná rekonstrukce. Termín dražby Q1/2025.',
   'DEBTORA CZ','info@debtora.cz','active'),

  ('Komerční objekt Ostrava — fire sale',
   'sale','nemovitosti',8900000,'CZK','Ostrava',
   'Komerční objekt 1 200 m², Ostrava-Poruba. Insolvence vlastníka, rychlý prodej do 60 dnů.',
   'Z 60 % pronajat, roční nájemní výnos 840 tis. Kč. Tržní ocenění 13,5 mil. Kč. Prodej pod tržní cenu z důvodu insolvence.',
   'DEBTORA CZ','info@debtora.cz','active'),

  ('Hledám NPL pohledávky — min. 5 mil. Kč',
   'buy','pohledavky',50000000,'CZK','Celá ČR',
   'Aktivní investor hledá NPL portfolia s face value od 5 mil. Kč. Spotřebitelské i B2B pohledávky.',
   'Investiční fond s 10letou zkušeností v oblasti distressed assets. Preferujeme portfolia s dokumentací a historickými daty. Rychlé uzavření transakce.',
   'DEBTORA CZ','info@debtora.cz','active')
ON CONFLICT DO NOTHING;
