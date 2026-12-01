# TutorLink UC - Backup and restore evidence

Generated: Tue Dec  1 08:33:36 UTC 2026  
Database: 8.0.46-0ubuntu0.24.04.4  
Result: **PASS**

## Commands

```bash
mysqldump --single-transaction --routines --triggers tutorlink_uc > backups/backup_20261201_083335.sql
mysql -e "CREATE DATABASE tutorlink_uc_restore_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql tutorlink_uc_restore_test < backups/backup_20261201_083335.sql
```

Backup file size: 35956 bytes

## Original vs restored

| item | original (tutorlink_uc) | restored (tutorlink_uc_restore_test) | match |
| --- | --- | --- | --- |
| Learner | 10 | 10 | yes |
| Tutor | 7 | 7 | yes |
| Subject | 8 | 8 | yes |
| TutorSubject | 16 | 16 | yes |
| TutoringSession | 25 | 25 | yes |
| SessionAudit | 45 | 45 | yes |
| Stored routines | 3 | 3 | yes |
| Triggers | 3 | 3 | yes |

Table checksums (TutoringSession, SessionAudit): original `3553383560 3909108470`, restored `3553383560 3909108470`.

Restored stored function works: `fn_tutor_appointment_count(1, CURDATE()) = 0`
