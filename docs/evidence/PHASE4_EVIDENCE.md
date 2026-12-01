# TutorLink UC - Phase 4 test evidence

Generated: Tue Dec 01 2026 16:29:04 GMT+0800 (Philippine Standard Time)  
Database: 8.0.46-0ubuntu0.24.04.4  
Result: **30 passed, 0 failed** of 30 test cases.

Regression tests for the defects found and fixed in Phase 4 (D1 to D5, see docs/TEST_REPORT.md), followed by the data integrity verification (db/integrity_check.sql), run after every Phase 2, 3 and 4 test so the database is checked in the state the tests left it in.

## 1. Defect regression tests

| id | requirement | input | expected | actual | pass |
| --- | --- | --- | --- | --- | --- |
| P4-01 | D1 login over plain HTTP keeps the user logged in | POST /api/login, then GET /api/session, no HTTPS | 200 and loggedIn true (cookie without Secure, SameSite=Lax) | 200 loggedIn=true; cookie: not Secure, SameSite=Lax | PASS |
| P4-02 | D1 login over HTTPS (Codespaces) still uses a Secure cookie | POST /api/login behind an HTTPS proxy | cookie has Secure and the configured SameSite | 200 cookie: Secure, SameSite=Lax | PASS |
| P4-03 | D1 a plain-HTTP user can use the API after login | GET /api/sessions over plain HTTP | 200 | 200 | PASS |
| P4-04 | D1 logout over plain HTTP ends the session | POST /api/logout, then GET /api/session | loggedIn false | 200 loggedIn=false | PASS |
| P4-05 | D2 tutor cannot accept a request after its start time | Juan accepts a Pending request dated 2 days ago | 409 accepted only before the session starts | 409 A request can be accepted only before the session starts. | PASS |
| P4-06 | D2 the trigger blocks the same change written straight in SQL | UPDATE ... SET status = 'Accepted' (past session) | error 50004 | 200 50004 A request can be accepted only before the session starts. | PASS |
| P4-07 | D2 the tutor can still decline a request nobody answered in time | Juan declines the stale request | 200 | 200 Session declined | PASS |
| P4-08 | D2 accepting an upcoming request still works | Juan accepts a future Pending request | 200 | 200 Session accepted | PASS |
| P4-09 | D3 a fresh seed has upcoming Pending/Accepted sessions to demo | Sample sessions dated today or later | 4 upcoming sample sessions | 200 4 upcoming | PASS |
| P4-10 | D4 sample audit trail follows BR-05 | Audit rows of sample session "Writing JOIN queries" | Pending -> Accepted -> Completed | 200 Pending -> Accepted -> Completed | PASS |
| P4-11 | D5 an out-of-range session id is rejected cleanly | PATCH /api/sessions/99999999999/status | 400 | 400 Invalid session ID | PASS |
| P4-12 | D5 an out-of-range tutor id is rejected cleanly | POST /api/sessions tutor_id 99999999999 | 400 | 400 Choose a valid tutor and subject | PASS |
| P4-13 | D5 an out-of-range subject filter is rejected cleanly | GET /api/tutors?subject_id=99999999999 | 400 | 400 Choose a valid subject | PASS |

## 2. Data integrity verification

| check_no | rule | problems | result |
| --- | --- | --- | --- |
| 1 | Email used by both an active learner and an active tutor account | 0 | OK |
| 2 | Student number used by both an active learner and an active tutor account | 0 | OK |
| 3 | Active tutor who teaches no subject | 0 | OK |
| 4 | BR-01 session shorter than 30 or longer than 120 minutes | 0 | OK |
| 5 | BR-02 session in a subject the tutor does not teach | 0 | OK |
| 6 | BR-02 tutor and learner are the same student | 0 | OK |
| 7 | BR-03 tutor has two overlapping Pending/Accepted sessions | 0 | OK |
| 8 | BR-03 learner has two overlapping Pending/Accepted sessions | 0 | OK |
| 9 | BR-04 tutor over the daily limit on a date | 0 | OK |
| 10 | BR-05 Completed status and completed_at do not match | 0 | OK |
| 11 | BR-05 session completed before its end time | 0 | OK |
| 12 | BR-06 rating on a session that is not Completed | 0 | OK |
| 13 | BR-06 feedback saved without a rating | 0 | OK |
| 14 | FR-12 session without its first audit row (request) | 0 | OK |
| 15 | FR-12 latest audit row does not match the current status | 0 | OK |
| 16 | FR-12 audit row records a status change BR-05 does not allow | 0 | OK |
| 17 | FR-12 audit chain broken (old status <> previous new status) | 0 | OK |

## 3. Totals for the whole run

| phase | passed | failed |
| --- | --- | --- |
| Phase 2 - core application | 31 | 0 |
| Phase 3 - advanced SQL | 44 | 0 |
| Phase 4 - defect fixes and integrity | 30 | 0 |
| Total | 105 | 0 |
