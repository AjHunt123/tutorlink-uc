# TutorLink UC — Technical Documentation

IMDBSYS / DBSYS32 · Phase 4 · Aljohn Niño A. Fornolles

TutorLink UC is a web application where UC Banilad learners find peer tutors by subject, request a session, and follow it from request to completion and rating. Every status change is recorded in an audit trail. This document describes how the system is built. For installation, see `SETUP_GUIDE.md`; for test results, see `TEST_REPORT.md`.

---

## 1. Architecture

```
 Browser (public/index.html: HTML + CSS + vanilla JavaScript)
     │  fetch('/api/...')  JSON, session cookie, header X-Requested-With: tutorlink
     ▼
 Node.js + Express 5  (server.js)
     ├─ middleware: JSON body, CSRF header check, static files, express-session
     ├─ routes/auth.js      register, login, logout, session
     ├─ routes/tutors.js    subjects, tutor directory, daily load, tutor profile & subjects, tutor dashboard
     ├─ routes/sessions.js  list, request, detail + audit, edit, status change, rating
     └─ routes/reports.js   subject demand, my summary
     │  mysql2/promise pool, pool.execute('... ? ...', params), CALL sp_...(?, ...)
     ▼
 MySQL 8  (database tutorlink_uc, user tutorlink_app)
     ├─ 6 InnoDB tables with PK, FK, UNIQUE, CHECK, ENUM, indexes
     ├─ fn_tutor_appointment_count          (stored function)
     ├─ sp_request_session, sp_update_session_status  (stored procedures)
     └─ trg_session_after_insert, trg_session_before_update, trg_session_after_update (triggers)
```

**Three layers of validation.** The browser gives immediate feedback (HTML `required`, `min`, `max`). Express checks the format, the login and the role. MySQL enforces every business rule inside the stored procedures and triggers, so the rules hold even for a client that bypasses the web pages.

### 1.1 Technology

| Layer | Technology |
| --- | --- |
| Front end | One page, `public/index.html` (HTML, CSS, vanilla JavaScript). No framework. |
| Back end | Node.js, Express 5, `express-session` (cookie session), `bcryptjs` (password hashing), `dotenv` |
| Database driver | `mysql2/promise`, connection pool of 10, `dateStrings: true`, session time zone `+08:00` |
| Database | MySQL 8.0.16+ (InnoDB, utf8mb4), so CHECK constraints are enforced |

### 1.2 Project structure

```
server.js                 Express app: middleware, CSRF check, session cookie, routes, /api/health
config/db.js              MySQL pool; sets time_zone on every connection
routes/auth.js            /api/register, /api/login, /api/logout, /api/session, /api/profile
routes/tutors.js          /api/subjects, /api/tutors, /api/tutors/:id/load, /api/tutor/*
routes/sessions.js        /api/sessions (list, request, detail, edit, status, rating)
routes/reports.js         /api/reports/subject-demand, /api/reports/my-summary
utils/dbCalls.js          logs every CALL, maps database errors to HTTP responses
utils/ids.js              positiveId(): accepts only ids that fit INT UNSIGNED
utils/sessionRules.js     date/time format checks; BR-01 for the edit route
public/index.html         all screens
db/schema.sql             tables, constraints, indexes
db/seed.sql               synthetic sample data (dates relative to CURDATE())
db/routines.sql           function, procedures, triggers
db/privileges.sql         least-privilege grants for tutorlink_app
db/integrity_check.sql    17 read-only data integrity checks
scripts/                  run-integrity-check.js, backup-restore-test.sh
tests/                    static tests, end-to-end test and evidence generator, constraint tests
docs/                     this documentation, test report, setup guide, defense guide, evidence/
```

---

## 2. Database design

### 2.1 Entity relationship summary

```
Learner 1 ──< TutoringSession >── 1 Tutor
                    │                 │
                    │ N               │ 1
                    ▼ 1               ▼ N
                 Subject 1 ──< TutorSubject (M:N link Tutor ↔ Subject)
TutoringSession 1 ──< SessionAudit
```

### 2.2 Tables

| Table | Key columns and constraints | Purpose |
| --- | --- | --- |
| `Learner` | PK `learner_id`; `student_no` UNIQUE; `email` UNIQUE; `password_hash` (bcrypt); `year_level` CHECK 1–6; `status` ENUM('Active','Inactive') | Learner accounts. Deactivated by status, never deleted |
| `Tutor` | PK `tutor_id`; `student_no`, `email` UNIQUE; `bio`; `max_daily_sessions` CHECK 1–6 DEFAULT 3; `status` ENUM | Tutor accounts, profile and daily limit |
| `Subject` | PK `subject_id`; `subject_code` UNIQUE; `subject_title` | Catalog of subjects (seed data) |
| `TutorSubject` | Composite PK (`tutor_id`, `subject_id`); FK to Tutor and Subject (RESTRICT) | Resolves the many-to-many link; the composite PK blocks a repeated subject |
| `TutoringSession` | PK `session_id`; FK `learner_id`, `tutor_id`, `subject_id` (RESTRICT); `topic`, `session_date`, `start_time`, `end_time`, `venue` NOT NULL; CHECK `end_time > start_time`; `status` ENUM DEFAULT 'Pending'; `rating` CHECK 1–5 NULL; `feedback`; `requested_at`; `completed_at` | One request and its session (the core transaction) |
| `SessionAudit` | PK `audit_id`; FK `session_id` (RESTRICT); `old_status`, `new_status` ENUM; `changed_by_role`; `changed_at`; `remarks` | Append-only status history, written by the triggers |

Indexes: `(tutor_id, session_date, status)` and `(learner_id, session_date, status)` on `TutoringSession` support the overlap check, the daily count and the list screens. There are UNIQUE indexes on `student_no`, `email` and `subject_code`.

**Design decisions.** Learners and tutors are separate tables because they have different attributes (bio, daily limit) and different permissions. Sessions and audit rows are never deleted: cancelling is a status change and history is append-only. That is why every foreign key uses `ON DELETE RESTRICT`. Status columns are ENUMs, so an invalid status cannot be stored. The rating is kept on the session row (one rating per session) rather than in a separate table, which makes BR-06's "only once" check a simple `rating IS NULL`.

### 2.3 Session status lifecycle (BR-05)

```
            ┌──────────► Declined   (tutor)                       final
 Pending ───┼──────────► Cancelled  (learner or tutor, before start, reason required)   final
   │        │
   │ Accepted (tutor, before start)
   ▼
 Accepted ──┬──────────► Completed  (tutor, after end time)       final
            └──────────► Cancelled  (learner or tutor, before start, reason required)   final
```

---

## 3. SQL objects (`db/routines.sql`)

| Object | Called from | What it does |
| --- | --- | --- |
| `fn_tutor_appointment_count(tutor_id, date) RETURNS INT` | `sp_request_session` (BR-04); `GET /api/tutors` (directory "1 / 3", FULL); `GET /api/tutors/:id/load` (request form); `GET /api/sessions` (queue); `GET /api/tutor/dashboard`; the edit route | Counts the tutor's Pending + Accepted sessions on that date |
| `sp_request_session(learner, tutor, subject, topic, date, start, end, venue, OUT session_id)` | `POST /api/sessions` | Starts a transaction; checks BR-01; locks the learner row, then the tutor row (`SELECT … FOR UPDATE`, always in that order to avoid deadlocks); checks BR-02, BR-03 (tutor and learner) and BR-04; inserts the Pending session; commits. An `EXIT HANDLER` rolls back and re-raises on any error, so nothing is partly saved. |
| `sp_update_session_status(session, actor_role, actor_id, new_status, remarks)` | `PATCH /api/sessions/:id/status`, `DELETE /api/sessions/:id` | Locks the session row; checks ownership (an unknown or foreign session gets the same "not found"); checks BR-05 transitions, who may make them, Accepted only before the start (Phase 4), Completed only after the end, Cancel only before the start with a reason; sets `@actor_role` and `@status_remarks` for the trigger; updates the status |
| `trg_session_after_insert` (AFTER INSERT) | Every new session | Writes the first audit row (NULL → Pending) |
| `trg_session_before_update` (BEFORE UPDATE) | Every UPDATE on `TutoringSession` | Repeats the BR-05 checks for any client; sets `completed_at`; BR-06: a rating only on a Completed session and only once |
| `trg_session_after_update` (AFTER UPDATE) | Every status change | Writes the audit row (old → new, role, remarks). A rejected change never reaches this trigger, so it leaves no audit row |

**Error convention.** Every rule failure is `SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '<readable message>', MYSQL_ERRNO = <code>`. The code only picks the HTTP status in `utils/dbCalls.js`:

| MYSQL_ERRNO | HTTP | Meaning |
| --- | --- | --- |
| 50001 | 400 | Invalid input or rule not met |
| 50002 | 404 | Not found (or not yours) |
| 50003 | 403 | Not allowed for this role |
| 50004 | 409 | Conflict with current data (overlap, daily limit, status change) |
| 1062 | 409 | Duplicate key |
| 1452 / 1451 | 400 / 409 | Foreign key problem |
| 3819, 4025 | 400 | CHECK constraint violated |
| anything else | 500 | Generic message to the user; details only in the server log |

### 3.1 Where each business rule is enforced

| Rule | Database | Express | Browser |
| --- | --- | --- | --- |
| BR-01 future, 30–120 min | `sp_request_session` | format check; full check on the edit route | `min` date, time inputs |
| BR-02 active tutor, teaches subject, not yourself | `sp_request_session` | registration blocks reused student numbers | only taught subjects offered |
| BR-03 no overlap | `sp_request_session` (row locks) | edit route | — |
| BR-04 daily limit | `sp_request_session` + `fn_tutor_appointment_count` | edit route | "FULL" shown |
| BR-05 status changes | `sp_update_session_status` + `trg_session_before_update` | status value check | buttons shown only when allowed |
| BR-06 rating | `trg_session_before_update` + CHECK 1–5 | rating route (owner, Completed, once) | rating form only on own Completed session |

---

## 4. API reference

All routes are under `/api`. Every request that is not a GET must send the header `X-Requested-With: tutorlink`. Responses are JSON; errors are `{ "message": "..." }`.

| Method & path | Who | Purpose |
| --- | --- | --- |
| `GET /health` | anyone | Server and database status |
| `POST /register` | guest | Create a learner or tutor account (tutor: `subject_ids`, `bio`, `max_daily_sessions`) and log in |
| `POST /login` · `POST /logout` | guest · user | Start or end the session |
| `GET /session` · `GET /profile` | anyone · user | Who is logged in |
| `GET /subjects` | anyone | Subject list |
| `GET /tutors?q=&subject_id=&sort=rating\|name&date=` | anyone | Tutor directory with subjects, average rating and daily load (Query 1) |
| `GET /tutors/:tutorId/load?date=` | anyone | One tutor's appointment count and limit on a date |
| `GET /tutor/dashboard` | tutor | Pending requests and today's count |
| `GET /tutor/profile` · `PUT /tutor/profile` | tutor | View or edit bio and daily limit |
| `POST /tutor/subjects` · `DELETE /tutor/subjects/:subjectId` | tutor | Add or remove a taught subject (at least one must remain; not while Pending/Accepted sessions use it) |
| `GET /sessions?status=&from=&to=&sort=date_desc\|date_asc\|status` | learner, tutor | My Sessions / tutor queue (Query 2 and Query 3) |
| `POST /sessions` | learner | Request a session, runs `CALL sp_request_session` |
| `GET /sessions/:sessionId` | owner | Session details with audit trail (Query 4) |
| `PUT /sessions/:sessionId` | owning learner | Edit a Pending request |
| `PATCH /sessions/:sessionId/status` `{status, remarks}` | owner | Accept, Decline, Cancel or Complete, runs `CALL sp_update_session_status` |
| `DELETE /sessions/:sessionId` `{remarks}` | owner | Cancel (a status change, never a delete) |
| `POST /sessions/:sessionId/rating` `{rating, feedback}` | owning learner | Rate a Completed session once |
| `GET /reports/subject-demand` | user | Sessions, completions and average rating per subject |
| `GET /reports/my-summary` | learner, tutor | My sessions by subject compared with the overall average |

---

## 5. Security

| Measure | Implementation |
| --- | --- |
| SQL injection | Every query uses `?` placeholders (`pool.execute`), including `CALL`. `ORDER BY` comes from a fixed whitelist, never from user text |
| Least privilege | The app connects as `tutorlink_app`: SELECT/INSERT/UPDATE on the data tables, DELETE only on `TutorSubject`, only SELECT/INSERT on `SessionAudit` (history cannot be edited), EXECUTE on the routines. Never `root` |
| Passwords | bcrypt (cost 12 for new accounts), 8–72 bytes |
| Sessions | `express-session`, HttpOnly cookie, id regenerated at login and registration, 8-hour lifetime. Secure + SameSite (`COOKIE_SAMESITE`, default None for the Codespaces preview) over HTTPS; SameSite=Lax over plain HTTP (Phase 4 fix D1) |
| CSRF | Every non-GET request needs `X-Requested-With: tutorlink`, which a cross-site form cannot send, and the API sends no CORS headers |
| Authorization | Login and role checks in Express; ownership in every `WHERE` clause; the actor check inside `sp_update_session_status`; other users' sessions return 404, so their existence isn't revealed |
| XSS | All user text is passed through `escapeHtml()` before it is inserted into the page |
| Secrets | `.env` is ignored by Git; `.env.example` has no secrets; backups (`backups/`) are ignored too |
| Input validation | Lengths, formats, whole numbers and id ranges (`utils/ids.js`) are checked before any SQL runs |

## 6. Time zone

Booking rules compare session times with "now". `server.js` sets `process.env.TZ = APP_TZ` (Asia/Manila), and `config/db.js` runs `SET time_zone = '+08:00'` on every pooled connection. So `NOW()` and `CURDATE()` inside the procedures and triggers use campus time even when the server runs in UTC (as Codespaces does). Test TC-42 checks this.

## 7. Concurrency

Two learners booking the same tutor at the same moment both enter `sp_request_session`. The first locks the tutor row (`FOR UPDATE`), and the second waits until the first commits, then sees the new session in its overlap and daily-limit checks. TC-43 (three simultaneous overlapping requests, exactly one saved) and TC-44 (five simultaneous requests against a limit of 3, exactly three saved) show this.

## 8. Logging

Every stored-procedure call is logged as `[CALL] sp_name(args)` and every rule rejection as `[RULE] context: message`. Unexpected errors are logged with their details, while the user sees only a generic message. `docs/evidence/server_call_log.txt` holds the log of the last test run.

## 9. Maintenance tasks

| Task | How |
| --- | --- |
| Check data integrity | `npm run integrity` (or run `db/integrity_check.sql` in Workbench) |
| Back up / test restore | `mysqldump --single-transaction --routines --triggers …`; `bash scripts/backup-restore-test.sh` |
| Deactivate an account | `UPDATE Learner SET status = 'Inactive' WHERE email = '…';` (the same for `Tutor`) |
| Add a subject | `INSERT INTO Subject (subject_code, subject_title) VALUES ('CODE', 'Title');` |
| Change a rule | Edit `db/routines.sql`, run it again as administrator, then run `npm run test:e2e` |
