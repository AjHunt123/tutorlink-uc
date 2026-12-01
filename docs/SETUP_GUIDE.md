# TutorLink UC — Setup Guide

IMDBSYS / DBSYS32 · Phase 4 · Aljohn Niño A. Fornolles

This guide takes a fresh machine to a running TutorLink UC with sample data. It covers two ways of running it:

* **A. GitHub Codespaces**: nothing to install, works on the lab computers through the browser.
* **B. Your own laptop** (Windows, macOS or Linux) with MySQL Workbench.

Both use the same SQL scripts and the same `.env` file. Expect about 10 minutes.

---

## What you need

| Item | Version | Notes |
| --- | --- | --- |
| MySQL Server | 8.0.16 or later | 8.0.16+ is required so that `CHECK` constraints are enforced |
| Node.js | 18 or later (22 recommended) | Only for option B; Codespaces already has it |
| A web browser | Chrome, Edge or Firefox | |
| The project | `github.com/AjHunt123/tutorlink-uc` | `git clone` or **Code → Download ZIP** |

---

## A. GitHub Codespaces (recommended for the lab)

1. Open `https://github.com/AjHunt123/tutorlink-uc`, click **Code → Codespaces → Create codespace on main**.
2. In the Codespaces terminal, install and start MySQL:

   ```bash
   sudo apt-get update && sudo apt-get install -y mysql-server
   sudo service mysql start
   ```

3. Create the database and the application user. Choose your own password in place of `choose-a-password`:

   ```bash
   sudo mysql -e "CREATE DATABASE IF NOT EXISTS tutorlink_uc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
   sudo mysql -e "CREATE USER IF NOT EXISTS 'tutorlink_app'@'localhost' IDENTIFIED BY 'choose-a-password';"
   ```

4. Load the four SQL scripts **in this order**:

   ```bash
   sudo mysql tutorlink_uc < db/schema.sql       # 6 tables, constraints, indexes
   sudo mysql tutorlink_uc < db/seed.sql         # sample data (dates relative to today)
   sudo mysql tutorlink_uc < db/routines.sql     # function, 2 procedures, 3 triggers
   sudo mysql tutorlink_uc < db/privileges.sql   # least-privilege rights for tutorlink_app
   ```

5. Configure and start the application:

   ```bash
   cp .env.example .env
   # edit .env: DB_USER=tutorlink_app, DB_PASSWORD=<your password>, SESSION_SECRET=<any long random text>
   npm install
   npm start
   ```

6. Codespaces shows a pop-up for port **3000**. Click **Open in Browser**, or open the **Ports** tab and click the globe icon.

> Codespaces stops after a period of inactivity. When you reopen it, run `sudo service mysql start` and `npm start` again. The data is kept.

---

## B. Your own laptop (Windows / macOS / Linux)

### B1. Install the software

* **MySQL Server 8** and **MySQL Workbench**. On Windows, use *MySQL Installer* and choose "Server only" + Workbench. Remember the `root` password you set.
* **Node.js LTS** from `nodejs.org`. Check it in a terminal with `node -v` and `npm -v`.

### B2. Create the database (MySQL Workbench)

1. Open Workbench and connect as `root`.
2. Open a new query tab and run (change the password):

   ```sql
   CREATE DATABASE IF NOT EXISTS tutorlink_uc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   CREATE USER IF NOT EXISTS 'tutorlink_app'@'localhost' IDENTIFIED BY 'choose-a-password';
   ```

3. Double-click `tutorlink_uc` in the **Schemas** panel so it is the default schema (shown in bold).
4. For each file, in this order: **File → Open SQL Script…**, choose the file, then click the lightning-bolt **Execute** button:
   1. `db/schema.sql`
   2. `db/seed.sql`
   3. `db/routines.sql` (Workbench understands the `DELIMITER` lines)
   4. `db/privileges.sql`

   Command-line alternative: `mysql -u root -p tutorlink_uc < db/schema.sql`, and so on for each file.

### B3. Run the application

```bash
cd tutorlink-uc
copy .env.example .env        # Windows (PowerShell: Copy-Item .env.example .env)
cp .env.example .env          # macOS / Linux
```

Edit `.env`:

```ini
DB_HOST=127.0.0.1
DB_USER=tutorlink_app
DB_PASSWORD=choose-a-password
DB_NAME=tutorlink_uc
SESSION_SECRET=any-long-random-text-at-least-32-characters
PORT=3000
APP_TZ=Asia/Manila
DB_TIMEZONE=+08:00
COOKIE_SAMESITE=none
```

Then run:

```bash
npm install
npm start
```

Open **http://localhost:3000**. Plain `http://localhost` works: since the Phase 4 fix (D1), the login cookie adapts to HTTP and HTTPS automatically.

---

## Demo accounts

All demo accounts use the password **`Password123`** (synthetic data only).

| Role | Email | Useful for |
| --- | --- | --- |
| Learner | `ana.lim@tutorlink.test` | Has Completed, Cancelled and Accepted sessions |
| Learner | `ben.torres@tutorlink.test` | Has an upcoming Pending request with Juan |
| Learner | `carla.mendoza@tutorlink.test` | Has an upcoming Accepted session with Juan |
| Tutor | `juan.delacruz@tutorlink.test` | DBSYS32, INTPROG, WEBDEV; one request to answer, one session to mark Completed |
| Tutor | `liza.navarro@tutorlink.test` | Daily limit 2, the easiest way to show "FULL" |

The sample session dates are relative to the day you load `seed.sql`. A fresh load always has past Completed sessions, one session held yesterday that is waiting to be marked Completed, and upcoming Pending and Accepted sessions.

---

## Check that everything works

| Check | Command | Expected |
| --- | --- | --- |
| Server and database connected | open `http://localhost:3000/api/health` | `{"status":"ok","database":"connected"}` |
| Fast tests (no database) | `npm test` | three "checks passed" lines |
| Data integrity | `npm run integrity` | `All 17 integrity checks passed` |
| Full end-to-end tests | `npm run test:e2e` | `Phase 2: 31 passed … Phase 3: 44 passed … Phase 4: 30 passed`, 0 failed |

`npm run test:e2e` adds test rows. **Reload the database before a demo** (see below). To include the trigger list in the evidence file, add an administrator login to `.env`:
`EVIDENCE_ADMIN_USER=root` and `EVIDENCE_ADMIN_PASSWORD=...`.

---

## Reset the database (before a demo or after the tests)

```bash
sudo mysql -e "DROP DATABASE tutorlink_uc; CREATE DATABASE tutorlink_uc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
sudo mysql tutorlink_uc < db/schema.sql
sudo mysql tutorlink_uc < db/seed.sql
sudo mysql tutorlink_uc < db/routines.sql
sudo mysql tutorlink_uc < db/privileges.sql
```

(In Workbench: run `DROP DATABASE tutorlink_uc; CREATE DATABASE …`, then run the four scripts again.) The `tutorlink_app` user stays, so `.env` doesn't change.

## Backup and restore

```bash
# backup (data + procedures + function + triggers)
mysqldump --single-transaction --routines --triggers -u root -p tutorlink_uc > backup_YYYYMMDD.sql
# restore into an empty database
mysql -u root -p tutorlink_uc < backup_YYYYMMDD.sql
```

To prove the backup really restores, run `bash scripts/backup-restore-test.sh`. It backs up, restores into a temporary database, compares row counts, checksums, routines and triggers, and writes `docs/evidence/BACKUP_RESTORE_EVIDENCE.md`. Keep a copy of each backup in a second place (for example, a cloud drive). Backups contain password hashes, so `backups/` is excluded from Git.

---

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `/api/health` says "Database connection failed" | MySQL not running, or wrong `.env` values | `sudo service mysql start` (Windows: start the *MySQL80* service); check `DB_USER` and `DB_PASSWORD` |
| `ER_ACCESS_DENIED_ERROR` in the terminal | Password in `.env` does not match the `CREATE USER` password | `ALTER USER 'tutorlink_app'@'localhost' IDENTIFIED BY '<new>';` and update `.env` |
| `ER_PROCACCESS_DENIED` or `execute command denied` | `privileges.sql` was not run, or was run before `routines.sql` | Run `db/privileges.sql` again as root |
| `FUNCTION … fn_tutor_appointment_count does not exist` | `routines.sql` not loaded | Run `db/routines.sql` as root |
| `ERROR 1064 near 'DELIMITER'` | `routines.sql` was pasted somewhere that does not support `DELIMITER` | Use the `mysql` client or Workbench's **Open SQL Script** |
| `SESSION_SECRET must be set` on start | `.env` missing or not in the project folder | `cp .env.example .env` and fill it in |
| `EADDRINUSE :3000` | Another program uses port 3000 | Set `PORT=3001` in `.env` |
| Every booking says "must be scheduled in the future" | Server clock or time zone wrong | Keep `APP_TZ=Asia/Manila` and `DB_TIMEZONE=+08:00`; check the computer's clock |
| No upcoming sessions in the demo | Database was loaded days ago, or the tests added rows | Reset the database (above) on the day of the demo |
| `npm install` blocked on a lab PC | No rights to install Node.js | Use option A (Codespaces) |
