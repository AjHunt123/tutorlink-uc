-- =============================================================================
-- TutorLink UC - Phase 4 data integrity verification
--
-- Every check counts the rows that BREAK a rule, so a healthy database shows 0
-- in the "problems" column for every check. Read-only: it changes nothing.
--
-- Run it any time (after loading the seed, after the tests, before the demo):
--   mysql -u tutorlink_app -p tutorlink_uc < db/integrity_check.sql
-- (the application user is enough: it only needs SELECT)
-- =============================================================================

SELECT check_no, rule, problems,
       CASE WHEN problems = 0 THEN 'OK' ELSE 'FAILED' END AS result
FROM (
  -- 1. Accounts ----------------------------------------------------------------
  SELECT 1 AS check_no,
         'Email used by both an active learner and an active tutor account' AS rule,
         (SELECT COUNT(*) FROM Learner l JOIN Tutor t ON t.email = l.email
           WHERE l.status = 'Active' AND t.status = 'Active') AS problems
  UNION ALL
  SELECT 2, 'Student number used by both an active learner and an active tutor account',
         (SELECT COUNT(*) FROM Learner l JOIN Tutor t ON t.student_no = l.student_no
           WHERE l.status = 'Active' AND t.status = 'Active')
  UNION ALL
  SELECT 3, 'Active tutor who teaches no subject',
         (SELECT COUNT(*) FROM Tutor t
           WHERE t.status = 'Active'
             AND NOT EXISTS (SELECT 1 FROM TutorSubject ts WHERE ts.tutor_id = t.tutor_id))

  -- 2. Sessions: booking rules (BR-01 to BR-04) -------------------------------
  UNION ALL
  SELECT 4, 'BR-01 session shorter than 30 or longer than 120 minutes',
         (SELECT COUNT(*) FROM TutoringSession
           WHERE TIMESTAMPDIFF(MINUTE, start_time, end_time) NOT BETWEEN 30 AND 120)
  UNION ALL
  SELECT 5, 'BR-02 session in a subject the tutor does not teach',
         (SELECT COUNT(*) FROM TutoringSession s
           WHERE NOT EXISTS (SELECT 1 FROM TutorSubject ts
                              WHERE ts.tutor_id = s.tutor_id AND ts.subject_id = s.subject_id)
             AND s.status IN ('Pending', 'Accepted'))
  UNION ALL
  SELECT 6, 'BR-02 tutor and learner are the same student',
         (SELECT COUNT(*) FROM TutoringSession s
            JOIN Learner l ON l.learner_id = s.learner_id
            JOIN Tutor t   ON t.tutor_id   = s.tutor_id
           WHERE l.student_no = t.student_no)
  UNION ALL
  SELECT 7, 'BR-03 tutor has two overlapping Pending/Accepted sessions',
         (SELECT COUNT(*) FROM TutoringSession a
            JOIN TutoringSession b
              ON b.tutor_id = a.tutor_id AND b.session_date = a.session_date
             AND b.session_id > a.session_id
             AND a.start_time < b.end_time AND a.end_time > b.start_time
           WHERE a.status IN ('Pending', 'Accepted') AND b.status IN ('Pending', 'Accepted'))
  UNION ALL
  SELECT 8, 'BR-03 learner has two overlapping Pending/Accepted sessions',
         (SELECT COUNT(*) FROM TutoringSession a
            JOIN TutoringSession b
              ON b.learner_id = a.learner_id AND b.session_date = a.session_date
             AND b.session_id > a.session_id
             AND a.start_time < b.end_time AND a.end_time > b.start_time
           WHERE a.status IN ('Pending', 'Accepted') AND b.status IN ('Pending', 'Accepted'))
  UNION ALL
  SELECT 9, 'BR-04 tutor over the daily limit on a date',
         (SELECT COUNT(*) FROM (
            SELECT s.tutor_id, s.session_date
              FROM TutoringSession s JOIN Tutor t ON t.tutor_id = s.tutor_id
             WHERE s.status IN ('Pending', 'Accepted')
             GROUP BY s.tutor_id, s.session_date, t.max_daily_sessions
            HAVING COUNT(*) > t.max_daily_sessions) over_limit)

  -- 3. Sessions: status and rating (BR-05, BR-06) ----------------------------
  UNION ALL
  SELECT 10, 'BR-05 Completed status and completed_at do not match',
         (SELECT COUNT(*) FROM TutoringSession
           WHERE (status = 'Completed') <> (completed_at IS NOT NULL))
  UNION ALL
  SELECT 11, 'BR-05 session completed before its end time',
         (SELECT COUNT(*) FROM TutoringSession
           WHERE status = 'Completed' AND completed_at < TIMESTAMP(session_date, end_time))
  UNION ALL
  SELECT 12, 'BR-06 rating on a session that is not Completed',
         (SELECT COUNT(*) FROM TutoringSession WHERE rating IS NOT NULL AND status <> 'Completed')
  UNION ALL
  SELECT 13, 'BR-06 feedback saved without a rating',
         (SELECT COUNT(*) FROM TutoringSession WHERE feedback IS NOT NULL AND rating IS NULL)

  -- 4. Audit trail (FR-12) -----------------------------------------------------
  UNION ALL
  SELECT 14, 'FR-12 session without its first audit row (request)',
         (SELECT COUNT(*) FROM TutoringSession s
           WHERE NOT EXISTS (SELECT 1 FROM SessionAudit a
                              WHERE a.session_id = s.session_id AND a.old_status IS NULL))
  UNION ALL
  SELECT 15, 'FR-12 latest audit row does not match the current status',
         (SELECT COUNT(*) FROM TutoringSession s
            JOIN SessionAudit a
              ON a.audit_id = (SELECT MAX(x.audit_id) FROM SessionAudit x WHERE x.session_id = s.session_id)
           WHERE a.new_status <> s.status)
  UNION ALL
  SELECT 16, 'FR-12 audit row records a status change BR-05 does not allow',
         (SELECT COUNT(*) FROM SessionAudit
           WHERE old_status IS NOT NULL
             AND NOT ((old_status = 'Pending'  AND new_status IN ('Accepted', 'Declined', 'Cancelled'))
                   OR (old_status = 'Accepted' AND new_status IN ('Completed', 'Cancelled'))))
  UNION ALL
  SELECT 17, 'FR-12 audit chain broken (old status <> previous new status)',
         (SELECT COUNT(*) FROM (
            SELECT old_status,
                   LAG(new_status) OVER (PARTITION BY session_id ORDER BY changed_at, audit_id) AS previous_status
              FROM SessionAudit) chain
           WHERE NOT (old_status <=> previous_status))
) checks
ORDER BY check_no;
