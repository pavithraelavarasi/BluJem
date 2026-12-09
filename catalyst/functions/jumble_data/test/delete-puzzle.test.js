'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { deletePuzzle } = require('../lib/delete-puzzle');

function fake(over = {}) {
	const calls = { rows: [], objects: [] };
	const deps = {
		findPuzzle: async () => ({ ROWID: '11', PuzzleId: 'p1', PublishDate: '2027-01-05', Slot: 'night', SheetKey: 'puzzles/2027-01-05/night/cartoon.png' }),
		hasPlays: async () => false,
		sheetInUse: async () => false,
		deleteRow: async (id) => { calls.rows.push(id); },
		deleteObject: async (k) => { calls.objects.push(k); },
		...over
	};
	return { deps, calls };
}

test('deletes the row and both pictures', async () => {
	const { deps, calls } = fake();
	const out = await deletePuzzle(deps, 'p1');
	assert.equal(out.status, 200);
	assert.deepEqual(calls.rows, ['11']);
	assert.deepEqual(calls.objects, ['puzzles/2027-01-05/night/cartoon.png', 'puzzles/2027-01-05/night/cartoon-wordless.png']);
	assert.equal(out.picturesRemoved, 2);
	assert.deepEqual(out.deleted, { id: 'p1', publishDate: '2027-01-05', slot: 'night' });
});

test('refuses when a player has played it, and removes nothing', async () => {
	const { deps, calls } = fake({ hasPlays: async () => true });
	const out = await deletePuzzle(deps, 'p1');
	assert.equal(out.status, 409);
	assert.deepEqual(calls.rows, []);
	assert.deepEqual(calls.objects, []);
});

test('unknown or empty id', async () => {
	assert.equal((await deletePuzzle(fake().deps, '')).status, 400);
	assert.equal((await deletePuzzle(fake({ findPuzzle: async () => null }).deps, 'nope')).status, 404);
});

test('keeps pictures another puzzle still uses', async () => {
	const { deps, calls } = fake({ sheetInUse: async () => true });
	const out = await deletePuzzle(deps, 'p1');
	assert.equal(out.status, 200);
	assert.deepEqual(calls.rows, ['11']);
	assert.deepEqual(calls.objects, []);
});

test('never touches an older sheet kept under another name', async () => {
	const { deps, calls } = fake({ findPuzzle: async () => ({ ROWID: '12', PuzzleId: 'p2', SheetKey: 'sheets/old-sheet.png' }) });
	const out = await deletePuzzle(deps, 'p2');
	assert.equal(out.status, 200);
	assert.deepEqual(calls.objects, []);
});

test('a picture that is already gone does not fail the delete', async () => {
	const { deps } = fake({ deleteObject: async () => { throw new Error('no such object'); } });
	const out = await deletePuzzle(deps, 'p1');
	assert.equal(out.status, 200);
	assert.equal(out.picturesRemoved, 0);
});
