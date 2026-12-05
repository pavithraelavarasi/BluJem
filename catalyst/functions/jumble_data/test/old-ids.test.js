'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const oldIds = require('../lib/old-ids');

/** A stand-in for the SDK app whose Users table maps old ids to new ones. */
function fakeApp(map, seen = []) {
	return {
		zcql: () => ({
			executeZCQLQuery: async (query) => {
				seen.push(query);
				const old = /OldId = '([^']*)'/.exec(query)[1];
				return map[old] ? [{ Users: { ROWID: map[old] } }] : [];
			}
		})
	};
}

test('does nothing until OLD_ID_LOOKUP is on', async () => {
	delete process.env.OLD_ID_LOOKUP;
	const caller = { id: '905', role: 'player' };
	assert.equal(await oldIds.adoptOldId(fakeApp({ '905': '247' }), caller), caller);
});

test('moves a token from before the move to the new id, once per instance', async () => {
	process.env.OLD_ID_LOOKUP = 'true';
	oldIds._known.clear();
	const seen = [];
	const app = fakeApp({ '90527000000099001': '24770000003799001' }, seen);
	const caller = { id: '90527000000099001', role: 'player', email: 'a@b.c' };
	const moved = await oldIds.adoptOldId(app, caller);
	assert.deepEqual(moved, { id: '24770000003799001', role: 'player', email: 'a@b.c', idv: 2 });
	await oldIds.adoptOldId(app, caller);
	assert.equal(seen.length, 1);
	delete process.env.OLD_ID_LOOKUP;
});

test('leaves a token signed after the move, and an unknown old id, as they are', async () => {
	process.env.OLD_ID_LOOKUP = 'true';
	oldIds._known.clear();
	const seen = [];
	const app = fakeApp({}, seen);
	const fresh = { id: '247', idv: 2 };
	assert.equal(await oldIds.adoptOldId(app, fresh), fresh);
	assert.equal(seen.length, 0);
	const stranger = { id: '905' };
	assert.equal(await oldIds.adoptOldId(app, stranger), stranger);
	assert.equal(await oldIds.adoptOldId(app, null), null);
	delete process.env.OLD_ID_LOOKUP;
});

test('a quote in an id cannot break out of the query', async () => {
	process.env.OLD_ID_LOOKUP = 'true';
	oldIds._known.clear();
	const seen = [];
	await oldIds.adoptOldId(fakeApp({}, seen), { id: "1' OR '1'='1" });
	assert.match(seen[0], /OldId = '1'' OR ''1''=''1'/);
	delete process.env.OLD_ID_LOOKUP;
});
