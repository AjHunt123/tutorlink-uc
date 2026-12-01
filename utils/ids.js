// Every primary key in TutorLink UC is INT UNSIGNED (1 to 4,294,967,295).
// An id outside that range can never match a row, so it is rejected up front
// with 400 instead of reaching MySQL and failing with "out of range" (Phase 4
// fix D5: such ids used to return a generic 500 error).
const MAX_ID = 4294967295;

function positiveId(value) {
  if (typeof value === 'string' && !/^\d+$/.test(value.trim())) return null;
  const id = Number(value);
  return Number.isInteger(id) && id > 0 && id <= MAX_ID ? id : null;
}

module.exports = { MAX_ID, positiveId };
