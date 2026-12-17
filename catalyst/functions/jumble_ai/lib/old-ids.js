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

/** The new ROWID for an old one, or '' when no player has it. */
async function newIdFor(app, oldId, usersTable = 'Users') {
	const id = String(oldId || '').trim();
	if (!id) return '';
	if (known.has(id)) return known.get(id);
	const rows = await app.zcql().executeZCQLQuery(
		// OldId may list several earlier ids, "oldOrg|development": any one finds the player.
		`SELECT ROWID FROM ${usersTable} WHERE OldId = '${quote(id)}' OR OldId LIKE '${quote(id)}|%' OR OldId LIKE '%|${quote(id)}'`
	);
	const found = rows.map((r) => r[usersTable]).filter(Boolean)[0];
	const value = found ? String(found.ROWID) : '';
	if (value) known.set(id, value);
	return value;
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

module.exports = { ID_VERSION, enabled, newIdFor, adoptOldId, _known: known };
