// Runs db/integrity_check.sql with the application's own connection settings
// (.env) and prints the result. Exit code 1 if any check finds a problem.
//   npm run integrity
const fs = require('fs');
const path = require('path');
const pool = require('../config/db');

async function main() {
  const sql = fs.readFileSync(path.join(__dirname, '..', 'db', 'integrity_check.sql'), 'utf8');
  const [rows] = await pool.query(sql);
  console.table(rows.map((row) => ({
    '#': row.check_no, rule: row.rule, problems: Number(row.problems), result: row.result,
  })));
  const failed = rows.filter((row) => Number(row.problems) > 0).length;
  console.log(failed ? `${failed} check(s) FAILED` : `All ${rows.length} integrity checks passed`);
  process.exitCode = failed ? 1 : 0;
}

main()
  .catch((error) => { console.error('Integrity check could not run:', error.message); process.exitCode = 1; })
  .finally(() => pool.end());
