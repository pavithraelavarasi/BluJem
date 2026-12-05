'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { copyOf, renamedKey, createdMillis, NATURAL } = require('../lib/migrate');

test('a copied player keeps the old id and the first sign-up time, without system columns', () => {
	const row = {
		ROWID: '90527000000099001', CREATORID: '1', CREATEDTIME: '2026-11-05 16:47:12:123', MODIFIEDTIME: 'x',
		Email: 'a@b.c', Name: '', Role: 'player', Active: true, Username: null
	};
	assert.deepEqual(copyOf('Users', row), {
		Email: 'a@b.c', Role: 'player', Active: true, OldId: '90527000000099001',
		JoinedAt: Date.UTC(2026, 10, 5, 11, 17, 12)
	});
});

test('other tables copy as they are, minus system columns', () => {
	assert.deepEqual(copyOf('Puzzles', { ROWID: '1', PuzzleId: 'p', Quip: '', Published: 'true' }), { PuzzleId: 'p', Published: 'true' });
});

test('a profile file moves to the new player id; other keys stay', () => {
	const ids = { '90527000000099001': '24770000003799001' };
	const idFor = (old) => ids[old];
	assert.equal(renamedKey('profiles/90527000000099001.json', idFor), 'profiles/24770000003799001.json');
	assert.equal(renamedKey('profiles/123.json', idFor), 'profiles/123.json');
	assert.equal(renamedKey('puzzles/2026-12-06/morning/cartoon.png', idFor), 'puzzles/2026-12-06/morning/cartoon.png');
});

test('rows are matched again on a second copy by their natural key', () => {
	assert.equal(NATURAL.PuzzleScores({ UserId: 'u', PuzzleId: 'p' }), 'u|p');
	assert.equal(NATURAL.Users({ OldId: '9' }), '9');
	assert.equal(createdMillis('nonsense'), null);
});
