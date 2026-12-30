'use strict';

/**
 * Player ids across the move to the Jambav org (docs/MOVE_TO_JAMBAV.md).
 *
 * A player's id is their ROWID in Users. Copying Users into the new project
 * gave every player a new ROWID and kept the old one in Users.OldId. A token
 * signed before the move still carries the old id; this turns it into the
 * new one, so nobody has to sign in again and no score is saved under an id
 * that no longer exists.
 *
 * Tokens signed after the move carry `idv: 2` (3 in Production) and are left alone. Nothing
 * happens unless OLD_ID_LOOKUP is "true" (set in the new project only).
 *
 * The same file is kept in jumble_auth/lib, jumble_ai/lib and jumble_data/lib.
 */

/**
 * Marks a token whose id is a ROWID in this project. TOKEN_IDV is set in the
 * Production environment only (to 3): a player's id there is not the one the
 * Development environment gave, so the tokens signed there (idv 2) are looked
 * up once, like the ones from before the first move.
 */
const ID_VERSION = Number(process.env.TOKEN_IDV) || 2;

const enabled = () => String(process.env.OLD_ID_LOOKUP || '').trim().toLowerCase() === 'true';

/** Old id -> new id, for as long as this function instance lives. */
const known = new Map();

const quote = (value) => String(value).replace(/'/g, "''");

/** The earlier ids in a Users.OldId, which lists several as "oldOrg|development". */
const idsIn = (value) => String(value || '').split('|').map((v) => v.trim()).filter(Boolean);

/** When the full OldId lists were last read, and how long to wait before reading them again. */
let listsReadAt = 0;
const LISTS_EVERY_MS = 60 * 1000;

/**
 * Every player's earlier ids, matched here in code. The query language's LIKE
 * never matches in this data store, so a player whose OldId lists two ids
 * cannot be found by asking it for "ends with |id".
 */
async function readOldIdLists(app, usersTable) {
	for (let start = 0; ; start += 300) {
		const page = (await app.zcql().executeZCQLQuery(
			`SELECT ROWID, OldId FROM ${usersTable} WHERE OldId IS NOT NULL LIMIT ${start}, 300`
		)).map((r) => r[usersTable]).filter(Boolean);
		for (const row of page) for (const id of idsIn(row.OldId)) known.set(id, String(row.ROWID));
		if (page.length < 300) return;
	}
}

/** The new ROWID for an old one, or '' when no player has it. */
async function newIdFor(app, oldId, usersTable = 'Users') {
	const id = String(oldId || '').trim();
	if (!id) return '';
	if (known.has(id)) return known.get(id);
	// A player with a single earlier id: one exact match.
	const rows = await app.zcql().executeZCQLQuery(
		`SELECT ROWID FROM ${usersTable} WHERE OldId = '${quote(id)}'`
	);
	const found = rows.map((r) => r[usersTable]).filter(Boolean)[0];
	if (found) {
		known.set(id, String(found.ROWID));
		return known.get(id);
	}
	// Several earlier ids: read the lists, but not more than once a minute for ids nobody has.
	if (Date.now() - listsReadAt >= LISTS_EVERY_MS) {
		listsReadAt = Date.now();
		await readOldIdLists(app, usersTable);
	}
	return known.get(id) || '';
}

/**
 * [caller] (the claims of a checked token) with its id moved to this
 * project's ROWID when it was signed before the move. A token whose old id
 * matches no player is returned as it is.
 */
async function adoptOldId(app, caller, usersTable = 'Users') {
	if (!caller || !enabled() || Number(caller.idv) === ID_VERSION) return caller;
	const id = await newIdFor(app, caller.id, usersTable);
	return id ? { ...caller, id, idv: ID_VERSION } : caller;
}

module.exports = { ID_VERSION, enabled, newIdFor, adoptOldId, _known: known, _reset: () => { known.clear(); listsReadAt = 0; } };
