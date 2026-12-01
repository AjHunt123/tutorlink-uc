# TutorLink UC - Backup and restore evidence

Generated: Tue Dec  1 08:29:17 UTC 2026  
Database: 8.0.46-0ubuntu0.24.04.4  
Result: **PASS**

## Commands

```bash
mysqldump --single-transaction --routines --triggers tutorlink_uc > backups/backup_20261201_082916.sql
mysql -e "CREATE DATABASE tutorlink_uc_restore_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql tutorlink_uc_restore_test < backups/backup_20261201_082916.sql
```

Backup file size: 35151 bytes

## Original vs restored

| item | original (tutorlink_uc) | restored (tutorlink_uc_restore_test) | match |
| --- | --- | --- | --- |
| Learner | 8 | 8 | yes |
| Tutor | 6 | 6 | yes |
| Subject | 8 | 8 | yes |
| TutorSubject | 15 | 15 | yes |
| TutoringSession | 24 | 24 | yes |
| SessionAudit | 43 | 43 | yes |
| Stored routines | 3 | 3 | yes |
| Triggers | 3 | 3 | yes |

Table checksums (TutoringSession, SessionAudit): original `2924406767 630120690`, restored `2924406767 630120690`.

Restored stored function works: `fn_tutor_appointment_count(1, CURDATE()) = 0`
