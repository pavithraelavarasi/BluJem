'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const oldIds = require('../lib/old-ids');

/**
 * A stand-in for the SDK app. [users] is the Users table: ROWID -> OldId.
 * Like the real store, it never matches LIKE, only "=" and a plain read.
 */
function fakeApp(users, seen = []) {
	return {
		zcql: () => ({
			executeZCQLQuery: async (query) => {
				seen.push(query);
				const exact = /OldId = '([^']*)'/.exec(query);
				if (exact) {
					return Object.entries(users).filter(([, old]) => old === exact[1].replace(/''/g, "'"))
						.map(([ROWID]) => ({ Users: { ROWID } }));
				}
				if (/LIKE/.test(query)) return [];
				const m = /LIMIT (\d+), (\d+)/.exec(query);
				const all = Object.entries(users).map(([ROWID, OldId]) => ({ Users: { ROWID, OldId } }));
				return all.slice(Number(m[1]), Number(m[1]) + Number(m[2]));
			}
		})
	};
}

const fresh = () => { oldIds._reset(); process.env.OLD_ID_LOOKUP = 'true'; };

test('does nothing until OLD_ID_LOOKUP is on', async () => {
	delete process.env.OLD_ID_LOOKUP;
	const caller = { id: '905', role: 'player' };
	assert.equal(await oldIds.adoptOldId(fakeApp({ '247': '905' }), caller), caller);
});

test('moves a token from before the move to the new id, once per instance', async () => {
	fresh();
	const seen = [];
	const app = fakeApp({ '24770000003799001': '90527000000099001' }, seen);
	const caller = { id: '90527000000099001', role: 'player', email: 'a@b.c' };
	const moved = await oldIds.adoptOldId(app, caller);
	assert.deepEqual(moved, { id: '24770000003799001', role: 'player', email: 'a@b.c', idv: 2 });
	await oldIds.adoptOldId(app, caller);
	assert.equal(seen.length, 1);
	delete process.env.OLD_ID_LOOKUP;
});

test('finds a player whose OldId lists two earlier ids, by either one', async () => {
	fresh();
	const app = fakeApp({ '98470000000024041': '90527000000150011|24770000003788451', '98470000000024042': '90527000000150012|24770000003788452' });
	// A token from the Development environment (no idv matching Production's TOKEN_IDV).
	const dev = await oldIds.adoptOldId(app, { id: '24770000003788451', idv: 1 });
	assert.equal(dev.id, '98470000000024041');
	const oldOrg = await oldIds.adoptOldId(app, { id: '90527000000150012' });
	assert.equal(oldOrg.id, '98470000000024042');
	delete process.env.OLD_ID_LOOKUP;
});

test('reads every page of players, not only the first', async () => {
	fresh();
	const users = {};
	for (let i = 0; i < 650; i += 1) users[String(1000 + i)] = `9${i}|8${i}`;
	const moved = await oldIds.adoptOldId(fakeApp(users), { id: '8649' });
	assert.equal(moved.id, '1649');
	delete process.env.OLD_ID_LOOKUP;
});

test('an id nobody has is left alone, and the lists are not re-read on every call', async () => {
	fresh();
	const seen = [];
	const app = fakeApp({ '1': '5|6' }, seen);
	const stranger = { id: '999' };
	assert.equal(await oldIds.adoptOldId(app, stranger), stranger);
	const before = seen.length;
	assert.equal(await oldIds.adoptOldId(app, stranger), stranger);
	assert.equal(seen.length, before + 1, 'only the cheap exact-match query repeats');
	delete process.env.OLD_ID_LOOKUP;
});

test('leaves a token signed after the move as it is', async () => {
	fresh();
	const seen = [];
	const tokenNow = { id: '247', idv: 2 };
	assert.equal(await oldIds.adoptOldId(fakeApp({}, seen), tokenNow), tokenNow);
	assert.equal(seen.length, 0);
	assert.equal(await oldIds.adoptOldId(fakeApp({}), null), null);
	delete process.env.OLD_ID_LOOKUP;
});

test('a quote in an id cannot break out of the query', async () => {
	fresh();
	const seen = [];
	await oldIds.adoptOldId(fakeApp({}, seen), { id: "1' OR '1'='1" });
	assert.match(seen[0], /OldId = '1'' OR ''1''=''1'/);
	delete process.env.OLD_ID_LOOKUP;
});
