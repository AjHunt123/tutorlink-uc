# TutorLink UC — Demonstration and Defense Guide

IMDBSYS / DBSYS32 · Phase 4 · Aljohn Niño A. Fornolles

Use this to rehearse the final demonstration and the defense of the database design. Part 1 is a timed demo script. Part 2 lists the questions a panel is likely to ask, with short answers you can explain in your own words.

---

## Before the demo (do this on the day itself)

1. Start MySQL and **reload the database** so the sample dates are fresh and the test rows are gone (`SETUP_GUIDE.md` → *Reset the database*).
2. Run `npm run integrity`. It should say *All 17 integrity checks passed*.
3. `npm start`, then open the app in two browser windows: a normal one (learner) and a private/incognito one (tutor), so you can be logged in as both at once.
4. Open MySQL Workbench on `tutorlink_uc` with the queries from Part 1, step 7 ready in a tab.
5. Have `docs/evidence/` and `docs/TEST_REPORT.md` open in case the panel asks for proof.

---

## Part 1 — Demo script (about 10 minutes)

| # | Show | Say (key point) | Account |
| --- | --- | --- | --- |
| 1 | Tutor directory: search "juan", filter by subject, sort by rating; the "Today: 1 / 3" load line | Query 1: Tutor JOIN TutorSubject JOIN Subject, average rating from a derived table, daily load from `fn_tutor_appointment_count` | Guest |
| 2 | Log in. The dashboard shows upcoming sessions and counts by status | Role-specific dashboard (FR-02); passwords are bcrypt hashes | `ana.lim@tutorlink.test` |
| 3 | Request a session with Juan (DBSYS32, a future date, 1 hour) → saved as **Pending** | The route runs `CALL sp_request_session(...)`: one transaction, row locks, BR-01 to BR-04 | Ana |
| 4 | Show three rejections: a past date; 15 minutes long; an overlapping time with the same tutor | The message comes straight from `SIGNAL SQLSTATE '45000'`, **and nothing is saved** | Ana |
| 5 | Show **FULL**: request Liza Navarro (limit 2) twice on one date, then a third time | BR-04 daily limit; the directory shows FULL for that date | Ana / `ben.torres@…` |
| 6 | Tutor window: pending request → **Accept** with a remark. Then on yesterday's session ("Writing stored procedures") → **Mark completed** | `CALL sp_update_session_status`; the triggers check BR-05 and write the audit row; `completed_at` is set by the trigger | `juan.delacruz@tutorlink.test` |
| 7 | Workbench: show the before/after rows (queries below) | The audit row exists only because the trigger wrote it; the app user can't UPDATE or DELETE audit rows | Workbench |
| 8 | Learner: rate the completed session 5 → the tutor's average changes in the directory. Try to rate again → rejected | BR-06, enforced by the route **and** `trg_session_before_update` | Ana |
| 9 | Session details → audit trail (Pending → Accepted → Completed, who, when, remarks) | FR-12; Query 4 with an ownership filter (another user gets "not found") | Ana |
| 10 | Workbench: try an illegal change directly in SQL (below) → error | Rules live in the database, so they hold even if someone bypasses the web app | Workbench |
| 11 | Reports page | Aggregates, GROUP BY, derived table and scalar subquery | Juan |

**Workbench queries for steps 7 and 10:**

```sql
-- step 7: the session and its history
SELECT session_id, status, rating, completed_at FROM TutoringSession ORDER BY session_id DESC LIMIT 3;
SELECT * FROM SessionAudit ORDER BY audit_id DESC LIMIT 5;
SELECT fn_tutor_appointment_count(1, CURDATE() + INTERVAL 2 DAY) AS juan_load;

-- step 10: the database rejects an illegal status change on its own.
-- Find the sample request "Packet tracer lab" (still Pending), then try to jump it to Completed.
SELECT session_id, status FROM TutoringSession WHERE topic = 'Packet tracer lab';
UPDATE TutoringSession SET status = 'Completed' WHERE session_id = 11;   -- use the id shown above
-- Error 50004: Invalid status change: Pending to Completed is not allowed.
-- (Using the primary key in WHERE also satisfies Workbench's safe-update mode.)

-- integrity: all 17 checks should show 0 problems
SOURCE db/integrity_check.sql;   -- or open the file and execute it
```

---

## Part 2 — Likely defense questions

### Database design

**Why separate `Learner` and `Tutor` tables instead of one `User` table with a role?**
They have different attributes (a tutor has a bio, a daily limit and taught subjects) and different permissions. Separate tables keep those columns NOT NULL where they belong, and make every foreign key specific: `TutoringSession.tutor_id` can only point at a tutor. The trade-off is that one student can't be both, and registration enforces that.

**What normal form is the design in?**
Third normal form. Every non-key column depends only on its table's key. The many-to-many link between tutors and subjects is its own table (`TutorSubject`) with a composite primary key. Derived values such as the average rating and the daily load are **computed** by queries and the stored function, not stored, so they can never get out of date.

**Why is the rating stored on `TutoringSession` instead of a `Rating` table?**
Each session has at most one rating, a 1-to-1 relationship, so a separate table would add a join with no benefit. "Rate only once" becomes a simple check that `rating IS NULL`, enforced by the trigger.

**Why `ON DELETE RESTRICT` everywhere?**
Sessions and their history are records that must never disappear. Cancelling is a status change and accounts are deactivated through `status`. RESTRICT makes it impossible to delete a learner, tutor or subject that still has sessions, so no session is ever orphaned.

**Why ENUM for status?**
The database itself refuses any status outside the five allowed values, no matter which client writes it.

**What are your indexes for?**
`(tutor_id, session_date, status)` serves the overlap check, the daily count and the tutor queue, which all filter by tutor, date and status. `(learner_id, session_date, status)` serves My Sessions and the learner overlap check. UNIQUE indexes on `student_no`, `email` and `subject_code` prevent duplicates and make login lookups by email fast.

**Why MySQL 8.0.16 or later?**
Earlier versions parse CHECK constraints but ignore them. From 8.0.16 they are enforced: test TC-35 shows `rating = 6` rejected.

### Stored procedure, function and triggers

**Why put the rules in stored procedures instead of only in Node.js?**
So they hold for *every* client (the web app, Workbench, a future mobile app) and run in one transaction close to the data. The checks and the insert happen while the tutor row is locked, which an application-only check can't guarantee.

**How does `sp_request_session` prevent double booking?**
It starts a transaction and locks the learner row, then the tutor row, with `SELECT … FOR UPDATE`. A second request for the same tutor waits until the first commits, then its overlap and daily-limit checks see the new session. TC-43 sends three overlapping requests at the same instant and exactly one is saved; TC-44 sends five against a limit of 3 and exactly three are saved. Locking always in the same order (learner, then tutor) avoids deadlocks.

**What happens if a rule fails halfway through?**
The procedure's `EXIT HANDLER FOR SQLEXCEPTION` runs `ROLLBACK` and re-raises the error, so nothing is partly saved. TC-08A shows the row counts in `TutoringSession` and `SessionAudit` unchanged after six rejected requests.

**Why both a procedure *and* a BEFORE UPDATE trigger checking BR-05? Isn't that duplication?**
The procedure gives the best message and checks *who* is acting (only the tutor may accept). The trigger is the safety net that applies to *any* UPDATE, including one typed straight into Workbench (TC-32, TC-33). Defense in depth.

**How does the trigger know who made the change? A trigger can't see the web user.**
The procedure sets the session variables `@actor_role` and `@status_remarks` just before its UPDATE, and the AFTER trigger reads them into the audit row. They are cleared right after, including in the error handler. Each pooled connection has its own variables and is held for the whole `CALL`, so two users can't mix them up. A change made outside the procedure is recorded as role `system`.

**Why is `fn_tutor_appointment_count` a function and not just a query?**
The same count is needed in five places: the procedure's daily-limit check, the directory, the request form, the tutor queue and the dashboard. One function means one definition of "load" (Pending + Accepted on that date), so the screens and the rule can never disagree.

**Why doesn't a rejected change leave an audit row?**
The BEFORE trigger raises the error, so the UPDATE never happens and the AFTER trigger never fires.

### Security

**How do you prevent SQL injection?**
Every query uses mysql2 placeholders (`?`) with `pool.execute`, including the `CALL` statements. User text is never concatenated into SQL. The only dynamic part, `ORDER BY`, is chosen from a fixed whitelist.

**What can the application's MySQL user do?**
Only what it needs: SELECT/INSERT/UPDATE on the data tables, DELETE only on `TutorSubject`, SELECT/INSERT (no UPDATE or DELETE) on `SessionAudit`, and EXECUTE on the routines. It isn't root and can't change the schema. TC-36 and TC-37 show an attempt to edit or delete history being denied.

**How do you stop one learner from seeing or changing another's session?**
Every query filters by the logged-in user's id (`WHERE learner_id = ?` or `tutor_id = ?`), and the procedure checks the actor. Someone else's session returns "not found", which doesn't even reveal that it exists (TC-21, TC-40).

**How are passwords stored?** As bcrypt hashes, never in plain text.

### Testing and Phase 4

**How did you test the system?**
105 automated end-to-end cases that drive the real server over HTTP and check the database after each step, 17 data-integrity checks, a backup/restore test and static checks, plus exploratory testing. The results are in `TEST_REPORT.md` and `docs/evidence/`.

**Did you find defects? What were they?**
Yes, five, all fixed with regression tests (`TEST_REPORT.md` Section 4). The most important: login only worked over HTTPS because the cookie was forced to Secure, and a tutor could accept a request after its time had passed. Both were missed because the original tests always simulated HTTPS and never tried a late accept. That's why Phase 4 added plain-HTTP tests.

**How do you know the data is consistent?**
`db/integrity_check.sql` runs 17 checks (overlaps, daily limits, ratings, the audit chain) and every one returned 0 problems, both on the fresh data and after all the tests. To show the checks really detect problems, they were also run on deliberately broken data, and they failed as expected.

**How would you recover from data loss?**
`mysqldump --single-transaction --routines --triggers` before each submission and demo, with a copy kept in a second place. The restore was tested into a clean database: same row counts, checksums, routines and triggers.

### Limitations (be honest; panels respect it)

* No admin portal: subjects come from seed data and accounts are deactivated in SQL (out of scope, proposal 10.2).
* A request nobody answers stays Pending after its date. It can't be accepted late (Phase 4 fix) and the tutor can decline it, but there is no automatic expiry. A MySQL scheduled EVENT could expire such requests.
* Logins are kept in server memory, so restarting the server logs everyone out. A production version would store sessions in MySQL.
* No notifications, calendar or rescheduling (out of scope).

**If you had more time, what would you add?**
An admin/coordinator portal, automatic expiry of stale requests with a scheduled EVENT, email notifications, and a MySQL-backed session store.
