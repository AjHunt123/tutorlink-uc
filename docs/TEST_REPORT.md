# TutorLink UC — Phase 4 Test Report

IMDBSYS / DBSYS32 · Case Study No. 12 (Campus Tutoring Sessions)
Student: Aljohn Niño A. Fornolles · TTH 12:30 – 3:00 PM
System: TutorLink UC — Campus Peer Tutoring Session Booking and Tracking System

---

## 1. Summary

| Item | Result |
| --- | --- |
| Automated test cases run | **105** (31 Phase 2, 44 Phase 3, 30 Phase 4) |
| Passed / failed | **105 passed, 0 failed** |
| Fast checks without a database (`npm test`) | 3 suites passed |
| Data integrity checks (`db/integrity_check.sql`) | **17 of 17 passed**, on the fresh seed and again after every test |
| Backup → restore into a clean database | Passed: same row counts, checksums, 3 routines, 3 triggers |
| Real-browser smoke test (Chromium, plain HTTP) | Login persists, no console errors |
| Defects found in Phase 4 | **5 defects + 1 test gap**, all fixed and covered by regression tests |
| Requirements covered | FR-01 to FR-12 and BR-01 to BR-06: every one has at least one passing test |

Environment: MySQL 8.0.46 (Ubuntu 24.04), Node.js 22, Express 5, mysql2 3, Chromium (Playwright). The time zone is Asia/Manila (`APP_TZ`, `DB_TIMEZONE=+08:00`).

The full, machine-generated results are in `docs/evidence/`:

| File | Contents |
| --- | --- |
| `PHASE2_EVIDENCE.md` | 31 Phase 2 test cases (accounts, profile CRUD, joins, filters) |
| `PHASE3_EVIDENCE.md` | 44 Phase 3 test cases, SQL objects, `fn_tutor_appointment_count` output, before/after tables, complex queries, server `CALL` log |
| `PHASE4_EVIDENCE.md` | 30 Phase 4 test cases (defect regressions + the 17 integrity checks) and run totals |
| `BACKUP_RESTORE_EVIDENCE.md` | Backup and restore comparison |
| `server_call_log.txt` | Raw server log of the test run |
| `screenshots/` | 15 screenshots of the working screens |

---

## 2. Scope and approach

Phase 4 (proposal Section 2.3) calls for complete functional and database testing, correction of defects, verification of data integrity, access control and error handling, a test report, a setup guide and technical documentation. The testing used five layers:

| Layer | Tool | What it proves |
| --- | --- | --- |
| 1. Static checks | `npm test` (`tests/phase2.test.js`, `phase3.static.test.js`, `phase4.static.test.js`) | Schema, booking-rule logic, SQL script contents, route wiring and defect fixes are in place, with no database needed |
| 2. End-to-end functional tests | `npm run test:e2e` (`tests/phase3.e2e.js`) | Starts the real server, drives it over HTTP exactly like the browser, logs in as 10 different users, and checks the HTTP response **and** the database after each step |
| 3. Database-level tests | Same run, direct SQL as `tutorlink_app` | Triggers, CHECK constraints and privileges hold even when the application is bypassed |
| 4. Data integrity verification | `db/integrity_check.sql` (`npm run integrity`) | 17 read-only checks that every stored row obeys the business rules and the audit trail is complete and consistent |
| 5. Exploratory testing | Manual `curl` probes, a Chromium browser, a code review of every route and screen | Found the defects in Section 4 that the existing suite did not catch |

Each test run starts from a freshly loaded database (`schema.sql`, `seed.sql`, `routines.sql`, `privileges.sql`).

---

## 3. Requirements coverage

| Requirement | Description (short) | Test cases | Result |
| --- | --- | --- | --- |
| FR-01 | Register learner/tutor, reject duplicates | P2-01 to P2-07 | Pass |
| FR-02 | Login, role-specific dashboard | P2-08, P2-09, P4-01 to P4-04 | Pass |
| FR-03 | Tutor profile, subjects, daily limit 1–6 | P2-10 to P2-17 | Pass |
| FR-04 | Directory search, filter, sort, detail | P2-18 to P2-21, TC-14 | Pass |
| FR-05 | Request a session (saved as Pending) | TC-01, TC-09, TC-12 | Pass |
| FR-06 | Validate every request, save nothing on failure | TC-03 to TC-08A, TC-10, TC-11, TC-13 | Pass |
| FR-07 | Tutor queue with daily load, accept/decline with remark | TC-02, TC-15, TC-29, P4-08 | Pass |
| FR-08 | My Sessions filters, sorting, detail page | P2-22 to P2-27 | Pass |
| FR-09 | Cancel before start, with a reason | TC-20, TC-22, TC-31, P2-30, P2-31 | Pass |
| FR-10 | Mark Completed only after the end time | TC-19, TC-23, TC-24 | Pass |
| FR-11 | One rating 1–5, tutor average updated | TC-25, TC-26, TC-35 | Pass |
| FR-12 | Status history recorded and shown | TC-45, P4-10, P4-I14 to P4-I17 | Pass |
| BR-01 | Future, 30–120 minutes, end after start | TC-03 to TC-06, TC-42, P2-29, P4-I04 | Pass |
| BR-02 | Active tutor, teaches the subject, not yourself | TC-07, TC-08, P4-I05, P4-I06 | Pass |
| BR-03 | No overlap for tutor or learner | TC-10 to TC-12, TC-43, P4-I07, P4-I08 | Pass |
| BR-04 | Daily limit | TC-13 to TC-15, TC-44, P4-I09 | Pass |
| BR-05 | Allowed status changes and who may make them | TC-17 to TC-19, TC-21, TC-30, TC-32, TC-33, P4-05 to P4-07, P4-I10, P4-I11, P4-I16 | Pass |
| BR-06 | Rate once, owner only, Completed only | TC-25, TC-27, TC-28, TC-34, P4-I12, P4-I13 | Pass |

### Access control, security and error handling

| Area | Test cases | Result |
| --- | --- | --- |
| Guests cannot read or create sessions | P2-27, TC-38 | Pass |
| Role checks (learner cannot use tutor APIs; only the tutor accepts/completes) | P2-17, TC-18 | Pass |
| Ownership (other users get 404, never someone else's data) | TC-21, TC-28, TC-40 | Pass |
| Audit table is append-only for the application user | TC-36, TC-37 | Pass |
| CSRF protection (custom header required) | TC-39 | Pass |
| Inactive accounts cannot log in | P2-09 | Pass |
| Concurrency: no double booking under simultaneous requests | TC-43, TC-44 | Pass |
| Invalid input gives a clear 400, not a server error | P2-04, P2-05, P2-11, P2-25, P4-11 to P4-13 | Pass |
| Rule violations show the database's message on the form | TC-03 to TC-13 (messages come from `SIGNAL SQLSTATE '45000'`) | Pass |
| XSS: user text is escaped before display | Code review of `public/index.html` (every `innerHTML` goes through `escapeHtml`) | Pass |
| SQL injection: all SQL is parameterized; `ORDER BY` uses whitelisted keys only | Code review of `routes/` | Pass |

---

## 4. Defects found and fixed in Phase 4

The Phase 2–3 suite passed 75 of 75, but exploratory testing found the following defects. Each was fixed, given a regression test, and re-tested. None of the fixes changed a table or column.

| ID | Severity | Defect | How it was found | Fix | Regression tests |
| --- | --- | --- | --- | --- | --- |
| D1 | Critical | **Login did not stick outside Codespaces.** Over plain `http://localhost` the server answered "Login successful", but the session cookie was marked `Secure`, so the browser never stored it and the user was logged out immediately. The tests had hidden this by sending a fake `X-Forwarded-Proto: https` header. | `curl` on plain HTTP, then confirmed in Chromium | `server.js`: the cookie uses `secure: 'auto'` (Secure only over HTTPS) and `SameSite=Lax` over plain HTTP; `routes/auth.js`: logout clears the cookie with the same options | P4-01 to P4-04, `phase4.static.test.js`, browser smoke test |
| D2 | High | **A tutor could accept a request after its time had passed.** A request for Nov 20 was accepted on Dec 1. BR-05 checked "Completed only after the end time" but nothing stopped a late Accept. | Exploratory API test | `sp_update_session_status` and `trg_session_before_update`: "A request can be accepted only before the session starts." The tutor can still **decline** an unanswered request. The screen hides Accept/Edit/Cancel once a session has started. | P4-05 to P4-08 |
| D3 | Medium | **Sample data went stale.** Every seed session had a fixed November 2026 date, so from December the demo had no upcoming sessions and every Pending request was already in the past. | Reviewing the seed against today's date | `db/seed.sql`: session dates are relative to `CURDATE()`; `requested_at` is always before the session | P4-09, P2-23 now uses relative dates |
| D4 | Medium | **Sample audit history broke BR-05.** The sample history showed Pending → Completed, skipping Accepted, and the request times came after the completion times. | Integrity check queries (checks 16 and 17 fail on the old seed: 4 and 8 rows) | `db/seed.sql`: sample history is Pending → Accepted → Completed (or → Declined / → Cancelled) in time order | P4-10, P4-I16, P4-I17 |
| D5 | Low | **Out-of-range IDs caused a server error.** An ID such as `99999999999` (larger than INT UNSIGNED) reached MySQL, failed with "out of range" and returned a generic 500. | Boundary-value API tests | `utils/ids.js` `positiveId()` rejects IDs outside 1 – 4,294,967,295 with 400; used by every route that takes an ID | P4-11 to P4-13, `phase4.static.test.js` |
| D6 | Test gap | The e2e suite always pretended to be HTTPS, which is why it missed D1. | Root-cause analysis of D1 | The test client can now act as a plain-HTTP browser and drops Secure/SameSite=None cookies the way a real browser does | P4-01 to P4-04 |

D2 is a refinement of BR-05, approved before implementation. Updated BR-05: *Pending → Accepted, Declined or Cancelled; Accepted → Completed or Cancelled. Declined, Completed and Cancelled are final. Accepted is allowed only before the start time; Completed only after the end time.*

### Re-test after the fixes

| Run | Phase 2 | Phase 3 | Phase 4 | Total |
| --- | --- | --- | --- | --- |
| Before fixes (original suite) | 31 / 31 | 44 / 44 | — | 75 / 75 (defects D1–D5 not detected) |
| After fixes | 31 / 31 | 44 / 44 | 30 / 30 | **105 / 105** |

The integrity script was also run against the **old** seed with a deliberately planted overlap. It reported problems in checks 7, 9, 14, 16 and 17, so the checks do detect bad data and don't pass trivially.

---

## 5. Data integrity verification

`db/integrity_check.sql` contains 17 read-only checks. Each counts the rows that break a rule, so every count must be 0. It ran on the fresh seed and again at the end of the e2e run, after more than 100 test actions (requests, accepts, declines, cancellations, completions, ratings, concurrent bookings).

| # | Rule checked | Fresh seed | After all tests |
| --- | --- | --- | --- |
| 1 | No email shared by an active learner and an active tutor | 0 | 0 |
| 2 | No student number shared by an active learner and an active tutor | 0 | 0 |
| 3 | Every active tutor teaches at least one subject | 0 | 0 |
| 4 | BR-01 every session lasts 30–120 minutes | 0 | 0 |
| 5 | BR-02 Pending/Accepted sessions are in a subject the tutor teaches | 0 | 0 |
| 6 | BR-02 no session where tutor and learner are the same student | 0 | 0 |
| 7 | BR-03 no overlapping tutor sessions | 0 | 0 |
| 8 | BR-03 no overlapping learner sessions | 0 | 0 |
| 9 | BR-04 no tutor over the daily limit | 0 | 0 |
| 10 | BR-05 `completed_at` is set exactly when the status is Completed | 0 | 0 |
| 11 | BR-05 no session completed before its end time | 0 | 0 |
| 12 | BR-06 ratings only on Completed sessions | 0 | 0 |
| 13 | BR-06 no feedback without a rating | 0 | 0 |
| 14 | FR-12 every session has its first audit row | 0 | 0 |
| 15 | FR-12 the latest audit row matches the current status | 0 | 0 |
| 16 | FR-12 every audited change is allowed by BR-05 | 0 | 0 |
| 17 | FR-12 the audit chain is unbroken (each old status = previous new status) | 0 | 0 |

Foreign keys (`ON DELETE RESTRICT`), `NOT NULL`, `UNIQUE`, `CHECK` and `ENUM` constraints make orphaned or out-of-range rows impossible at the database level. TC-35 shows the CHECK constraint rejecting a rating of 6.

---

## 6. Backup and restore test

`scripts/backup-restore-test.sh` runs `mysqldump --single-transaction --routines --triggers`, restores the file into a new, empty database, and compares the two (see `docs/evidence/BACKUP_RESTORE_EVIDENCE.md`). The restored database had identical row counts in all six tables, identical `CHECKSUM TABLE` values for `TutoringSession` and `SessionAudit`, all 3 stored routines and all 3 triggers, and `fn_tutor_appointment_count` returned the same result. **Passed.**

---

## 7. Known limitations (accepted, out of scope)

These are design decisions documented in the proposal (Section 10.2) or found during testing. None is a defect against the approved scope.

| Limitation | Reason / workaround |
| --- | --- |
| No administrator portal; subjects come from seed data and accounts are deactivated in SQL (`UPDATE … SET status = 'Inactive'`) | Out of scope (proposal 10.2) |
| One student cannot hold both a learner and a tutor account (registration rejects a reused student number or email) | Keeps BR-02 ("not yourself") simple and reliable. The database rule is still enforced and tested (TC-08) |
| A user who is deactivated while logged in keeps their current login until it expires (8 hours) | New requests are still blocked by `sp_request_session` (inactive learner). A shorter session time or a status check on every request could be added |
| A request that nobody answered stays Pending after its date | It no longer counts toward any future daily limit. The tutor can decline it, and since D2 it can't be accepted late. Automatic expiry would need a scheduled event (out of scope) |
| "Edit request" (learner changes a Pending request) runs its checks in Express, not in a stored procedure | Not in the proposal's SQL object plan. It uses a transaction, row locks and `fn_tutor_appointment_count` |
| No email or SMS notifications, no availability calendar or rescheduling | Out of scope (proposal 10.2) |
| Sessions live in server memory (`express-session` MemoryStore), so a server restart logs everyone out | Fine for a single-server class project. A production deployment would use a MySQL session store |

---

## 8. How to repeat this test run

```bash
# fresh database
sudo mysql -e "DROP DATABASE IF EXISTS tutorlink_uc; CREATE DATABASE tutorlink_uc CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
for f in schema seed routines privileges; do sudo mysql tutorlink_uc < db/$f.sql; done

npm test                              # static checks
npm run integrity                     # 17 integrity checks on the fresh seed
npm run test:e2e                      # 105 end-to-end cases, writes docs/evidence/
bash scripts/backup-restore-test.sh   # backup and restore evidence
```

Reload the database afterwards before a demo, because the e2e run adds test rows.
