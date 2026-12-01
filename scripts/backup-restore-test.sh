#!/usr/bin/env bash
# Phase 4 backup and restore test (proposal Section 8.4).
#
# 1. Backs up tutorlink_uc with mysqldump (data, routines and triggers).
# 2. Restores the backup into a new, empty database (tutorlink_uc_restore_test).
# 3. Compares row counts and SQL objects, checks the restored function works.
# 4. Writes docs/evidence/BACKUP_RESTORE_EVIDENCE.md and drops the test database.
#
# Run as a MySQL administrator (mysqldump needs more rights than tutorlink_app):
#   bash scripts/backup-restore-test.sh              (uses: sudo mysql)
#   MYSQL="mysql -u root -p" MYSQLDUMP="mysqldump -u root -p" bash scripts/backup-restore-test.sh
set -euo pipefail

DB="${DB_NAME:-tutorlink_uc}"
TEST_DB="${DB}_restore_test"
MYSQL="${MYSQL:-sudo mysql}"
MYSQLDUMP="${MYSQLDUMP:-sudo mysqldump}"
BACKUP_DIR="${BACKUP_DIR:-backups}"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP="$BACKUP_DIR/backup_${STAMP}.sql"
OUT="docs/evidence/BACKUP_RESTORE_EVIDENCE.md"
mkdir -p "$BACKUP_DIR" docs/evidence

echo "1/4 Backing up $DB to $BACKUP"
$MYSQLDUMP --single-transaction --routines --triggers "$DB" > "$BACKUP"

echo "2/4 Restoring into empty database $TEST_DB"
$MYSQL -e "DROP DATABASE IF EXISTS \`$TEST_DB\`; CREATE DATABASE \`$TEST_DB\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
$MYSQL "$TEST_DB" < "$BACKUP"

echo "3/4 Comparing original and restored databases"
summary_sql() {
  cat <<SQL
SELECT 'Learner' AS item, COUNT(*) AS n FROM \`$1\`.Learner
UNION ALL SELECT 'Tutor', COUNT(*) FROM \`$1\`.Tutor
UNION ALL SELECT 'Subject', COUNT(*) FROM \`$1\`.Subject
UNION ALL SELECT 'TutorSubject', COUNT(*) FROM \`$1\`.TutorSubject
UNION ALL SELECT 'TutoringSession', COUNT(*) FROM \`$1\`.TutoringSession
UNION ALL SELECT 'SessionAudit', COUNT(*) FROM \`$1\`.SessionAudit
UNION ALL SELECT 'Stored routines', COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = '$1'
UNION ALL SELECT 'Triggers', COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = '$1';
SQL
}
ORIGINAL="$($MYSQL -N -e "$(summary_sql "$DB")")"
RESTORED="$($MYSQL -N -e "$(summary_sql "$TEST_DB")")"
FN="$($MYSQL -N "$TEST_DB" -e "SELECT CONCAT('fn_tutor_appointment_count(1, CURDATE()) = ', fn_tutor_appointment_count(1, CURDATE()));")"
CHECKSUM_ORIG="$($MYSQL -N -e "CHECKSUM TABLE \`$DB\`.TutoringSession, \`$DB\`.SessionAudit" | awk '{print $2}' | paste -sd' ')"
CHECKSUM_REST="$($MYSQL -N -e "CHECKSUM TABLE \`$TEST_DB\`.TutoringSession, \`$TEST_DB\`.SessionAudit" | awk '{print $2}' | paste -sd' ')"
VERSION="$($MYSQL -N -e "SELECT VERSION();")"

RESULT="PASS"
[ "$ORIGINAL" = "$RESTORED" ] || RESULT="FAIL"
[ "$CHECKSUM_ORIG" = "$CHECKSUM_REST" ] || RESULT="FAIL"

{
  echo "# TutorLink UC - Backup and restore evidence"
  echo
  echo "Generated: $(date)  "
  echo "Database: $VERSION  "
  echo "Result: **$RESULT**"
  echo
  echo "## Commands"
  echo
  echo '```bash'
  echo "mysqldump --single-transaction --routines --triggers $DB > $BACKUP"
  echo "mysql -e \"CREATE DATABASE $TEST_DB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;\""
  echo "mysql $TEST_DB < $BACKUP"
  echo '```'
  echo
  echo "Backup file size: $(wc -c < "$BACKUP") bytes"
  echo
  echo "## Original vs restored"
  echo
  echo "| item | original ($DB) | restored ($TEST_DB) | match |"
  echo "| --- | --- | --- | --- |"
  paste <(echo "$ORIGINAL") <(echo "$RESTORED") | while IFS=$'\t' read -r item n1 _ n2; do
    [ "$n1" = "$n2" ] && m="yes" || m="NO"
    echo "| $item | $n1 | $n2 | $m |"
  done
  echo
  echo "Table checksums (TutoringSession, SessionAudit): original \`$CHECKSUM_ORIG\`, restored \`$CHECKSUM_REST\`."
  echo
  echo "Restored stored function works: \`$FN\`"
} > "$OUT"

echo "4/4 Dropping $TEST_DB"
$MYSQL -e "DROP DATABASE \`$TEST_DB\`;"
echo "Backup/restore test: $RESULT  (evidence: $OUT, backup kept in $BACKUP)"
[ "$RESULT" = "PASS" ]
