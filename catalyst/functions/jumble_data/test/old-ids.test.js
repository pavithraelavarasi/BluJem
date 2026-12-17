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

test('an id is found anywhere in a player\'s list of earlier ids', async () => {
	process.env.OLD_ID_LOOKUP = 'true';
	oldIds._known.clear();
	const seen = [];
	await oldIds.adoptOldId(fakeApp({}, seen), { id: '24770000003799001' });
	assert.match(seen[0], /OldId = '24770000003799001' OR OldId LIKE '24770000003799001\|%' OR OldId LIKE '%\|24770000003799001'/);
	delete process.env.OLD_ID_LOOKUP;
});

test('in Production (TOKEN_IDV=3) a token signed in Development is moved, and a Production one is left alone', async () => {
	process.env.TOKEN_IDV = '3';
	process.env.OLD_ID_LOOKUP = 'true';
	delete require.cache[require.resolve('../lib/old-ids')];
	const prod = require('../lib/old-ids');
	assert.equal(prod.ID_VERSION, 3);
	const app = fakeApp({ '24770000003799001': '24770000004100001' });
	const moved = await prod.adoptOldId(app, { id: '24770000003799001', idv: 2 });
	assert.deepEqual(moved, { id: '24770000004100001', idv: 3 });
	const mine = { id: '24770000004100001', idv: 3 };
	assert.equal(await prod.adoptOldId(app, mine), mine);
	delete process.env.TOKEN_IDV;
	delete process.env.OLD_ID_LOOKUP;
	delete require.cache[require.resolve('../lib/old-ids')];
});
