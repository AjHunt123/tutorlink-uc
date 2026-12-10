// Phase 4 fast checks (no database needed): the defect fixes are in place.
//   npm test
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { positiveId, MAX_ID } = require('../utils/ids');

const read = (file) => fs.readFileSync(path.join(__dirname, '..', file), 'utf8');

// D5: ids must fit MySQL INT UNSIGNED
assert.strictEqual(positiveId('1'), 1);
assert.strictEqual(positiveId(42), 42);
assert.strictEqual(positiveId(String(MAX_ID)), MAX_ID);
assert.strictEqual(positiveId(MAX_ID + 1), null, 'id above INT UNSIGNED is rejected');
assert.strictEqual(positiveId('99999999999'), null);
for (const bad of ['0', '-1', '1.5', 'abc', '1e3', '', null, undefined, {}, []]) {
  assert.strictEqual(positiveId(bad), null, `rejects ${JSON.stringify(bad)}`);
}

// D1: the session cookie is not forced to Secure (plain-HTTP login works)
const server = read('server.js');
assert.ok(/secure:\s*'auto'/.test(server), 'cookie secure is auto');
assert.ok(!/secure:\s*true/.test(server), 'cookie is not forced to Secure');
assert.ok(!/sameSite:\s*'none'[^\n]*\n[^\n]*secure:\s*true/.test(read('routes/auth.js')), 'logout clears the cookie with matching options');

// D2: accepting after the start time is blocked in the procedure AND the trigger
const routines = read('db/routines.sql');
assert.strictEqual((routines.match(/A request can be accepted only before the session starts\./g) || []).length, 2,
  'rule present in sp_update_session_status and trg_session_before_update');

// D3: no hard-coded calendar dates in the sample sessions
const seed = read('db/seed.sql');
assert.ok(!/DATE '\d{4}-\d{2}-\d{2}'/.test(seed), 'seed dates are relative to CURDATE()');
assert.ok(/CURDATE\(\)/.test(seed));

// D4: sample audit history goes through Accepted before Completed
assert.ok(/'Pending', 'Accepted', 'tutor'/.test(seed), 'seed writes the Accepted audit step');

// Integrity script: 17 read-only checks
const integrity = read('db/integrity_check.sql');
assert.strictEqual((integrity.match(/^\s*(SELECT|UNION ALL\s*\n\s*SELECT) \d+,|SELECT 1 AS check_no/gm) || []).length >= 1, true);
assert.ok(!/\b(INSERT|UPDATE|DELETE|DROP|ALTER)\b/i.test(integrity.replace(/--.*$/gm, '')), 'integrity check is read-only');

// Login password visibility control
const page = read('public/index.html');
assert.ok(/id="toggleLoginPassword"/.test(page), 'login page has a password visibility button');
assert.ok(/aria-controls="loginPassword"/.test(page), 'password visibility button identifies the login field');
assert.ok(/loginPassword\.type\s*===\s*'password'/.test(page), 'password visibility control toggles the login field');

console.log('Phase 4 defect-fix checks passed');
