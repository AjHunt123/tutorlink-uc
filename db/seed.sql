-- TutorLink UC seed data (synthetic only, no real student information)
-- Every demo account uses the password: Password123
-- Safe to run again: subjects, tutors, learners and sessions are not duplicated
-- Session dates are relative to the day you load this script (see below)

INSERT INTO Subject (subject_code, subject_title) VALUES
('DBSYS32', 'Database Systems 2'),
('INTPROG', 'Integrative Programming'),
('WEBDEV',  'Web Development'),
('NETWORK', 'Networking'),
('DSALGO',  'Data Structures and Algorithms'),
('OOP',     'Object-Oriented Programming'),
('SYSANA',  'Systems Analysis and Design'),
('MOBDEV',  'Mobile Application Development')
ON DUPLICATE KEY UPDATE subject_title = VALUES(subject_title);

INSERT INTO Tutor (student_no, full_name, email, password_hash, program, year_level, bio, max_daily_sessions) VALUES
('99-0001', 'Juan Dela Cruz',   'juan.delacruz@tutorlink.test',   '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 4, 'Enjoys explaining SQL, joins and stored procedures with real examples.', 3),
('99-0002', 'Maria Santos',     'maria.santos@tutorlink.test',    '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSCS', 3, 'Patient with beginners in programming and object-oriented design.', 3),
('99-0003', 'Paolo Reyes',      'paolo.reyes@tutorlink.test',     '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 3, 'Networking labs, subnetting and algorithm practice.', 3),
('99-0004', 'Liza Navarro',     'liza.navarro@tutorlink.test',    '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 4, 'Mobile app development and systems analysis help.', 2),
('99-0005', 'Marco Villanueva', 'marco.villanueva@tutorlink.test','$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSCS', 4, 'Data structures, algorithms and database design.', 4)
ON DUPLICATE KEY UPDATE full_name = VALUES(full_name);

INSERT INTO Learner (student_no, full_name, email, password_hash, program, year_level) VALUES
('98-0001', 'Ana Lim',        'ana.lim@tutorlink.test',        '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 3),
('98-0002', 'Ben Torres',     'ben.torres@tutorlink.test',     '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 2),
('98-0003', 'Carla Mendoza',  'carla.mendoza@tutorlink.test',  '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSCS', 2),
('98-0004', 'Dino Garcia',    'dino.garcia@tutorlink.test',    '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIT', 1),
('98-0005', 'Eli Ramos',      'eli.ramos@tutorlink.test',      '$2b$10$0D2oWsdqm0P0k44v04JRpuWGRCQnkIGzdExXz8Ol1a4/qpy78SEEq', 'BSIS', 3)
ON DUPLICATE KEY UPDATE full_name = VALUES(full_name);

INSERT IGNORE INTO TutorSubject (tutor_id, subject_id)
SELECT t.tutor_id, s.subject_id
FROM (
  SELECT 'juan.delacruz@tutorlink.test' AS email, 'DBSYS32' AS code UNION ALL
  SELECT 'juan.delacruz@tutorlink.test', 'INTPROG' UNION ALL
  SELECT 'juan.delacruz@tutorlink.test', 'WEBDEV' UNION ALL
  SELECT 'maria.santos@tutorlink.test', 'INTPROG' UNION ALL
  SELECT 'maria.santos@tutorlink.test', 'OOP' UNION ALL
  SELECT 'maria.santos@tutorlink.test', 'WEBDEV' UNION ALL
  SELECT 'paolo.reyes@tutorlink.test', 'NETWORK' UNION ALL
  SELECT 'paolo.reyes@tutorlink.test', 'DSALGO' UNION ALL
  SELECT 'liza.navarro@tutorlink.test', 'MOBDEV' UNION ALL
  SELECT 'liza.navarro@tutorlink.test', 'OOP' UNION ALL
  SELECT 'liza.navarro@tutorlink.test', 'SYSANA' UNION ALL
  SELECT 'marco.villanueva@tutorlink.test', 'DSALGO' UNION ALL
  SELECT 'marco.villanueva@tutorlink.test', 'DBSYS32' UNION ALL
  SELECT 'marco.villanueva@tutorlink.test', 'INTPROG'
) m
JOIN Tutor t ON t.email = m.email
JOIN Subject s ON s.subject_code = m.code;

-- -----------------------------------------------------------------------------
-- Sample sessions (Phase 4 fix D3). Dates are relative to the day the script is
-- run (CURDATE()), so a freshly loaded database always has past Completed /
-- Declined / Cancelled sessions AND upcoming Pending / Accepted sessions to demo.
-- day_offset = days from today (negative = past). requested_at is always in the
-- past (3 days before the session, or 3 days ago for upcoming sessions).
-- Session 7 (Ana with Juan, yesterday) is Accepted and waits to be marked
-- Completed: the demo and test TC-23 use it.
-- -----------------------------------------------------------------------------
INSERT INTO TutoringSession
  (learner_id, tutor_id, subject_id, topic, session_date, start_time, end_time, venue,
   status, rating, feedback, requested_at, completed_at)
SELECT l.learner_id, t.tutor_id, s.subject_id, d.topic,
       DATE_ADD(CURDATE(), INTERVAL d.day_offset DAY), d.start_time, d.end_time, d.venue,
       d.status, d.rating, d.feedback,
       TIMESTAMP(DATE_SUB(LEAST(DATE_ADD(CURDATE(), INTERVAL d.day_offset DAY), CURDATE()), INTERVAL 3 DAY), '09:00:00'),
       CASE WHEN d.status = 'Completed'
            THEN TIMESTAMP(DATE_ADD(CURDATE(), INTERVAL d.day_offset DAY), ADDTIME(d.end_time, '00:05:00'))
       END
FROM (
  SELECT 'ana.lim@tutorlink.test' AS learner_email, 'juan.delacruz@tutorlink.test' AS tutor_email, 'DBSYS32' AS code,
         'Writing JOIN queries' AS topic, -28 AS day_offset, TIME '14:00:00' AS start_time, TIME '15:00:00' AS end_time,
         'UC Banilad Library' AS venue, 'Completed' AS status, 5 AS rating, 'Very clear explanations.' AS feedback
  UNION ALL
  SELECT 'ben.torres@tutorlink.test', 'juan.delacruz@tutorlink.test', 'DBSYS32',
         'Normalization practice', -26, TIME '10:00:00', TIME '11:00:00',
         'CCS Lounge', 'Completed', 4, 'Helpful, went a little fast.'
  UNION ALL
  SELECT 'carla.mendoza@tutorlink.test', 'maria.santos@tutorlink.test', 'INTPROG',
         'Intro to REST endpoints', -27, TIME '13:00:00', TIME '14:30:00',
         'UC Banilad Library', 'Completed', 5, 'Great examples.'
  UNION ALL
  SELECT 'dino.garcia@tutorlink.test', 'paolo.reyes@tutorlink.test', 'NETWORK',
         'Subnetting basics', -25, TIME '15:00:00', TIME '16:00:00',
         'Room 301', 'Completed', NULL, NULL
  UNION ALL
  SELECT 'ana.lim@tutorlink.test', 'maria.santos@tutorlink.test', 'WEBDEV',
         'CSS layout help', -21, TIME '09:00:00', TIME '10:00:00',
         'CCS Lounge', 'Cancelled', NULL, NULL
  UNION ALL
  SELECT 'ben.torres@tutorlink.test', 'paolo.reyes@tutorlink.test', 'NETWORK',
         'Routing review', -20, TIME '16:00:00', TIME '17:00:00',
         'Room 301', 'Declined', NULL, NULL
  UNION ALL
  SELECT 'ana.lim@tutorlink.test', 'juan.delacruz@tutorlink.test', 'DBSYS32',
         'Writing stored procedures', -1, TIME '14:00:00', TIME '15:00:00',
         'UC Banilad Library', 'Accepted', NULL, NULL
  UNION ALL
  SELECT 'carla.mendoza@tutorlink.test', 'juan.delacruz@tutorlink.test', 'WEBDEV',
         'Express routes and forms', 2, TIME '16:00:00', TIME '17:00:00',
         'CCS Lounge', 'Accepted', NULL, NULL
  UNION ALL
  SELECT 'ben.torres@tutorlink.test', 'juan.delacruz@tutorlink.test', 'INTPROG',
         'Connecting Node.js to MySQL', 2, TIME '17:30:00', TIME '18:30:00',
         'UC Banilad Library', 'Pending', NULL, NULL
  UNION ALL
  SELECT 'dino.garcia@tutorlink.test', 'maria.santos@tutorlink.test', 'OOP',
         'Classes and inheritance', 3, TIME '10:00:00', TIME '11:00:00',
         'CCS Lounge', 'Pending', NULL, NULL
  UNION ALL
  SELECT 'eli.ramos@tutorlink.test', 'paolo.reyes@tutorlink.test', 'NETWORK',
         'Packet tracer lab', 4, TIME '13:00:00', TIME '14:00:00',
         'Room 301', 'Pending', NULL, NULL
) d
JOIN Learner l ON l.email = d.learner_email
JOIN Tutor t ON t.email = d.tutor_email
JOIN Subject s ON s.subject_code = d.code
-- Safe to run again (even on another day): one sample session per learner, tutor and topic.
WHERE NOT EXISTS (
  SELECT 1 FROM TutoringSession x
  WHERE x.learner_id = l.learner_id
    AND x.tutor_id = t.tutor_id
    AND x.topic = d.topic
);

-- -----------------------------------------------------------------------------
-- Audit history for the sample sessions (Phase 4 fix D4). The sample rows are
-- inserted directly (before routines.sql creates the triggers), so their history
-- is written here, following BR-05 exactly:
--   Pending -> Accepted -> Completed      Pending -> Declined      Pending -> Cancelled
-- (Previously the sample history showed Pending -> Completed, which BR-05 forbids.)
-- Safe to run again.
-- -----------------------------------------------------------------------------
INSERT INTO SessionAudit (session_id, old_status, new_status, changed_by_role, changed_at, remarks)
SELECT s.session_id, NULL, 'Pending', 'learner', s.requested_at, 'Session requested (sample data)'
  FROM TutoringSession s
 WHERE NOT EXISTS (SELECT 1 FROM SessionAudit a WHERE a.session_id = s.session_id AND a.old_status IS NULL);

INSERT INTO SessionAudit (session_id, old_status, new_status, changed_by_role, changed_at, remarks)
SELECT s.session_id, 'Pending', 'Accepted', 'tutor', s.requested_at + INTERVAL 1 DAY, 'Accepted (sample data)'
  FROM TutoringSession s
 WHERE s.status IN ('Accepted', 'Completed')
   AND NOT EXISTS (SELECT 1 FROM SessionAudit a WHERE a.session_id = s.session_id AND a.new_status = 'Accepted');

INSERT INTO SessionAudit (session_id, old_status, new_status, changed_by_role, changed_at, remarks)
SELECT s.session_id,
       CASE WHEN s.status = 'Completed' THEN 'Accepted' ELSE 'Pending' END,
       s.status,
       CASE WHEN s.status = 'Cancelled' THEN 'learner' ELSE 'tutor' END,
       CASE s.status
         WHEN 'Completed' THEN s.completed_at
         WHEN 'Declined'  THEN s.requested_at + INTERVAL 1 DAY
         ELSE s.requested_at + INTERVAL 2 DAY
       END,
       CASE s.status
         WHEN 'Completed' THEN 'Completed (sample data)'
         WHEN 'Declined'  THEN 'Declined (sample data): not available that day'
         ELSE 'Cancelled (sample data): schedule conflict'
       END
  FROM TutoringSession s
 WHERE s.status IN ('Completed', 'Declined', 'Cancelled')
   AND NOT EXISTS (SELECT 1 FROM SessionAudit a WHERE a.session_id = s.session_id AND a.new_status = s.status);
