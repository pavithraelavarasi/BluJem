'use strict';

const { SLOTS, defaultSlot } = require('./slots');

const slotOf = (row) => (SLOTS[row.Slot] ? row.Slot : defaultSlot(String(row.PublishDate)));
const nameOf = (slot) => (SLOTS[slot] ? SLOTS[slot].label : slot);

/**
 * Where an upload lands, and whether it may.
 *
 *   sameDay   every puzzle row already on the target date
 *   editing   the puzzle row being edited (found by its id), or null for a new upload
 *   date,slot where the admin wants it
 *   replace   the admin has been warned and confirmed replacing what is there
 *
 * An upload never overwrites a different puzzle by accident:
 *  - a NEW upload into a taken slot is a 'conflict' until [replace] is set
 *  - an EDIT may change date and slot freely (a puzzle put in the wrong slot),
 *    but moving onto a slot another puzzle holds is 'blocked': that one has to
 *    be moved or deleted first, since two puzzles cannot share a slot.
 */
function place({ sameDay, editing, date, slot, replace = false }) {
	const here = sameDay
		.filter((r) => slotOf(r) === slot && (!editing || String(r.PuzzleId) !== String(editing.PuzzleId)))
		// The one already out comes first: it is what a new upload replaces.
		.sort((a, b) => Number(String(b.Published) === 'true') - Number(String(a.Published) === 'true'));
	const label = `${date} · ${nameOf(slot)}`;

	if (editing) {
		const moved = editing.PublishDate !== date || slotOf(editing) !== slot;
		if (moved && here.length) {
			return { status: 'blocked', moved, occupant: here[0], message: `${label} already has a puzzle. Open that one and move or delete it first, or pick another slot.` };
		}
		return { status: 'ok', current: editing, moved, extras: here };
	}
	if (here.length && !replace) {
		return { status: 'conflict', occupant: here[0], message: `${label} already has a puzzle${String(here[0].Published) === 'true' ? ' that is live' : ''}. Uploading will replace it.` };
	}
	return { status: 'ok', current: here[0] || null, moved: false, extras: here.slice(1) };
}

module.exports = { place, slotOf };
