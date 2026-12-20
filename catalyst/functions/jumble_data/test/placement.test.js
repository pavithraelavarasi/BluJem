'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { place } = require('../lib/placement');

const row = (id, slot, extra = {}) => ({ PuzzleId: id, PublishDate: '2026-12-21', Slot: slot, Published: 'true', ...extra });

test('a new upload into an empty slot just goes there', () => {
	const r = place({ sameDay: [row('a', 'morning')], editing: null, date: '2026-12-21', slot: 'night' });
	assert.equal(r.status, 'ok');
	assert.equal(r.current, null);
});

test('a new upload into a taken slot is a warning until the admin confirms', () => {
	const sameDay = [row('a', 'night')];
	const warned = place({ sameDay, editing: null, date: '2026-12-21', slot: 'night' });
	assert.equal(warned.status, 'conflict');
	assert.match(warned.message, /2026-12-21 · Night already has a puzzle that is live/);
	const confirmed = place({ sameDay, editing: null, date: '2026-12-21', slot: 'night', replace: true });
	assert.equal(confirmed.status, 'ok');
	assert.equal(confirmed.current.PuzzleId, 'a');
});

test('an edit may move a puzzle to an empty slot or another date', () => {
	const mine = row('a', 'morning');
	const toNight = place({ sameDay: [mine], editing: mine, date: '2026-12-21', slot: 'night' });
	assert.equal(toNight.status, 'ok');
	assert.equal(toNight.moved, true);
	assert.equal(toNight.current, mine);
	const toNextDay = place({ sameDay: [], editing: mine, date: '2026-12-22', slot: 'morning' });
	assert.equal(toNextDay.status, 'ok');
	assert.equal(toNextDay.moved, true);
});

test('an edit in place is not a move', () => {
	const mine = row('a', 'morning');
	const r = place({ sameDay: [mine], editing: mine, date: '2026-12-21', slot: 'morning' });
	assert.equal(r.status, 'ok');
	assert.equal(r.moved, false);
});

test('moving onto a slot another puzzle holds is blocked, never overwritten', () => {
	const mine = row('a', 'morning');
	const r = place({ sameDay: [mine, row('b', 'night')], editing: mine, date: '2026-12-21', slot: 'night', replace: true });
	assert.equal(r.status, 'blocked');
	assert.equal(r.occupant.PuzzleId, 'b');
});

test('a row with no slot counts as its date\'s default slot', () => {
	const old = { PuzzleId: 'o', PublishDate: '2026-12-21', Published: 'true' };
	const r = place({ sameDay: [old], editing: null, date: '2026-12-21', slot: 'morning' });
	assert.equal(r.status, 'conflict');
});
