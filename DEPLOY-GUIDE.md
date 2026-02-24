# DEBTORA CZ — Deployment Guide
## Hetzner VPS + Coolify (Self-hosted)

---

## Co tato architektura dělá

Místo Supabase + Vercel spouštíš všechno na svém vlastním serveru v Německu:

| Komponenta | Co nahrazuje | Co dělá |
|---|---|---|
| **PostgreSQL** (Docker) | Supabase database | Ukládá inzeráty, uživatele, zprávy |
| **MinIO** (Docker) | Supabase Storage | Ukládá fotky a dokumenty |
| **Node.js API** (Docker) | Supabase Functions | REST API pro vše |
| **Nginx** (Docker) | Vercel | Servíruje web + proxy na API |
| **Coolify** | Vercel dashboard | Správa deploymentů přes GUI |

Celý stack běží v Docker kontejnerech na jednom Hetzner serveru.

---

## KROK 1: Vytvoř Hetzner účet a server

### 1.1 — Registrace

1. Jdi na https://hetzner.com/cloud
2. Klikni **Get started**
3. Vytvoř účet (e-mail + platební karta nebo PayPal)
4. Po registraci klikni na **Cloud** v horním menu

### 1.2 — Vytvoř projekt

1. Klikni **+ New Project**
2. Název: `debtora`
3. Klikni **Add Server**

### 1.3 — Nastav server

| Nastavení | Hodnota |
|---|---|
| Location | **Falkenstein (Germany)** nebo Nuremberg |
| Image | **Ubuntu 24.04** |
| Type | **CX32** (4 vCPU, 8 GB RAM, 80 GB) — €6.80/měsíc |
| SSH Key | Přidej svůj SSH klíč (viz níže) |
| Name | `debtora-prod` |

### 1.4 — SSH klíč (pokud nemáš)

Na Macu/Linuxu:
```bash
ssh-keygen -t ed25519 -C "debtora"
# Stiskni Enter 3x (přijmi výchozí umístění, bez hesla)
cat ~/.ssh/id_ed25519.pub
# Zkopíruj výstup — to je tvůj veřejný klíč
```

Ve Windows (PowerShell):
```powershell
ssh-keygen -t ed25519
type $env:USERPROFILE\.ssh\id_ed25519.pub
```

Obsah souboru `.pub` vlož do Hetzner → Add SSH Key.

### 1.5 — Klikni Create & Buy

Po vytvoření uvidíš IP adresu serveru (např. `65.21.100.200`). **Poznamenej si ji.**

---

## KROK 2: Přihlas se na server a nainstaluj Coolify

```bash
ssh root@TVOJE_IP
```

Jakmile jsi přihlášen, nainstaluj Coolify jedním příkazem:

```bash
curl -fsSL https://cdn.coollabs.io/coolify/install.sh | bash
```

Instalace trvá 2–5 minut. Na konci uvidíš:
```
✓ Coolify is installed!
Access: http://TVOJE_IP:8000
```

---

## KROK 3: Nastav Coolify

### 3.1 — Otevři Coolify

V prohlížeči: `http://TVOJE_IP:8000`

Vytvoř admin účet (jméno + e-mail + heslo).

### 3.2 — Přidej server (Localhost)

Coolify se automaticky nabídne přidat `localhost` — klikni **Use localhost**.

### 3.3 — Přidej projekt

1. Vlevo klikni **Projects**
2. **+ Add** → název `debtora-cz`
3. Environment: `production`

---

## KROK 4: Nahraj kód na GitHub

Před deploymentem potřebuješ mít kód na GitHubu.

```bash
# Rozbal stažený ZIP
cd ~/Downloads
unzip debtora-hetzner.zip -d ~/debtora-hetzner
cd ~/debtora-hetzner

# Inicializuj Git
git init
git add .
git commit -m "Initial commit: DEBTORA CZ (Hetzner stack)"
git branch -M main

# Na GitHub.com vytvoř nový repo (Private) pojmenovaný "debtora-cz"
# Pak:
git remote add origin https://github.com/TVOJE_JMENO/debtora-cz.git
git push -u origin main
```

---

## KROK 5: Nastav proměnné prostředí

### 5.1 — Zkopíruj .env.example

Na svém počítači (nebo na serveru):

```bash
cp .env.example .env
```

Edituj `.env` — nastav silná hesla:

```
POSTGRES_PASSWORD=vymysli_silne_heslo_min_20_znaku
MINIO_ROOT_PASSWORD=dalsi_silne_heslo
JWT_SECRET=nahodny_retezec_min_64_znaku_napr_pouzij_generator
ADMIN_PASSWORD_HASH=275655e6c91a4b36f50a75a110b00f4de359c7a64ecfe304c7ca3a03a20ca4ec
CORS_ORIGIN=https://tvoje-domena.cz
```

> **Pozor:** `.env` nikdy nepushuj na GitHub! Je v `.gitignore`.

### 5.2 — Vygeneruj admin hash pro vlastní heslo

```bash
echo -n "tvoje_heslo" | sha256sum
# nebo na Macu:
echo -n "tvoje_heslo" | shasum -a 256
```

Výsledný hash vlož do `ADMIN_PASSWORD_HASH=`.

---

## KROK 6: Deploy přes Coolify

### 6.1 — Připoj GitHub

V Coolify: **Settings** → **Source Control** → **+ Add GitHub App**

Přihlás se do GitHubu a povol přístup k repozitáři `debtora-cz`.

### 6.2 — Vytvoř service (Docker Compose)

1. Jdi do **Projects** → `debtora-cz` → `production`
2. Klikni **+ New Resource**
3. Vyber **Docker Compose**
4. Zvol svůj GitHub repo → branch `main`
5. Docker Compose file: `docker-compose.yml`
6. Klikni **Save**

### 6.3 — Přidej Environment Variables

Ve Coolify (u vytvořené service) klikni na **Environment Variables**.

Přidej všechny proměnné z `.env`:
- `POSTGRES_PASSWORD`
- `MINIO_ROOT_PASSWORD`
- `JWT_SECRET`
- `ADMIN_PASSWORD_HASH`
- `CORS_ORIGIN`
- atd.

### 6.4 — Deploy!

Klikni **Deploy** → Coolify stáhne kód z GitHubu, sestaví Docker image a spustí všechny kontejnery.

Sleduj logy — po úspěšném deployi uvidíš:
```
✓ DEBTORA API running on port 3000
✓ MinIO bucket "debtora-files" ready
```

---

## KROK 7: Nastav doménu a SSL

### 7.1 — Nastav DNS

Na svém registrátoru domény (např. Wedos, ZONER, Forpsi) přidej A záznamy:

```
@     → TVOJE_IP
www   → TVOJE_IP
```

DNS propagace trvá 5 min – 48 hodin.

### 7.2 — SSL v Coolify

V Coolify u service → **Domains** → vlož svou doménu:
```
https://debtora.cz
https://www.debtora.cz
```

Coolify automaticky vygeneruje Let's Encrypt SSL certifikát. ✓

---

## KROK 8: Budoucí změny (deployment workflow)

Po jakékoliv změně v kódu:

```bash
cd ~/debtora-hetzner

# Uprav soubory...

git add .
git commit -m "Popis změny"
git push
```

Coolify automaticky zaznamená nový commit a nasadí aktualizaci (auto-deploy).
Nebo klikni **Redeploy** manuálně v Coolify dashboard.

---

## KROK 9: Zálohy

### PostgreSQL záloha

Na serveru:
```bash
docker exec debtora_postgres pg_dump -U debtora debtora > backup_$(date +%Y%m%d).sql
```

### MinIO záloha

Přes MinIO konzoli (http://TVOJE_IP:9001) — login s MINIO_ROOT_USER/MINIO_ROOT_PASSWORD.
Nebo použij `mc` (MinIO client) pro synchronizaci souborů.

---

## Přehled portů

| Služba | Port | Přístup |
|---|---|---|
| Web + API | 80, 443 | Veřejný internet |
| Coolify admin | 8000 | Jen ty (přidej do firewallu) |
| MinIO konzole | 9001 | Jen ty (přidej do firewallu) |

### Zabezpeč Hetzner Firewall

V Hetzner → projekt → **Firewalls** → **Create Firewall**:

Povol příchozí:
- Port 22 (SSH) — jen tvoje IP!
- Port 80 (HTTP)
- Port 443 (HTTPS)

Porty 8000 a 9001 nech zavřené pro veřejnost (přistupuj přes SSH tunel nebo VPN).

```bash
# SSH tunel pro Coolify z bezpečí domova
ssh -L 8000:localhost:8000 root@TVOJE_IP
# Pak otevři http://localhost:8000
```

---

## Rychlá reference

| Akce | Příkaz/URL |
|---|---|
| Admin panel | `https://tvoje-domena.cz/admin` |
| Coolify dashboard | `http://TVOJE_IP:8000` |
| MinIO konzole | `http://TVOJE_IP:9001` |
| Zkontroluj logy API | `docker logs debtora_api` |
| Zkontroluj logy DB | `docker logs debtora_postgres` |
| Restart všeho | `docker-compose restart` |
| Status kontejnerů | `docker ps` |
| Celkové náklady | ~€7-8/měsíc |
