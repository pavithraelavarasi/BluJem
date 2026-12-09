'use strict';

const { wordlessKey } = require('./wordless');

/** Pictures this app made itself; older sheets under other names are never touched. */
const OWN_PICTURES = /^(puzzles|drafts)\//;

/**
 * Deletes one puzzle the admin no longer wants (a test, a mistake), unless a
 * player has started or finished it: removing it would wipe their scores, so
 * the admin is told to edit it instead. The puzzle row goes first, then its
 * cartoon and wordless picture, but only when no other puzzle still uses them.
 *
 * [deps] does the storage work, so this can be tested alone:
 *   findPuzzle(id)            the puzzle row, or null
 *   hasPlays(id)              whether any player has a score or completion for it
 *   sheetInUse(key, rowId)    whether another puzzle row uses that picture
 *   deleteRow(rowId), deleteObject(key)
 */
async function deletePuzzle(deps, puzzleId) {
	const id = String(puzzleId || '').trim();
	if (!id) return { status: 400, error: 'id is required.' };
	const row = await deps.findPuzzle(id);
	if (!row) return { status: 404, error: 'That puzzle is not there. It may already be deleted.' };
	if (await deps.hasPlays(id)) {
		return { status: 409, error: 'Players have already played this puzzle, so deleting it would wipe their scores. Edit it instead.' };
	}
	await deps.deleteRow(row.ROWID);

	let picturesRemoved = 0;
	const key = String(row.SheetKey || '');
	if (OWN_PICTURES.test(key) && !(await deps.sheetInUse(key, row.ROWID))) {
		for (const k of [key, wordlessKey(key)]) {
			try {
				await deps.deleteObject(k);
				picturesRemoved++;
			} catch (e) { /* a picture that is not there is fine */ }
		}
	}
	return { status: 200, deleted: { id, publishDate: row.PublishDate, slot: row.Slot }, picturesRemoved };
}

module.exports = { deletePuzzle };
