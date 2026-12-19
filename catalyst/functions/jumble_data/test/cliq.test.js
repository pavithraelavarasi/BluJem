'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { clock, solveMessage, configured, notifySolve } = require('../lib/cliq');

const env = { CLIQ_BOT_URL: 'https://cliq.example/bot?zapikey=secret', CLIQ_USER: 'admin@example.com' };

test('the time reads as minutes and seconds', () => {
	assert.equal(clock(134), '2:14');
	assert.equal(clock(59), '0:59');
	assert.equal(clock(600), '10:00');
	assert.equal(clock(null), '0:00');
});

test('the message names the player and the time, with a star for a perfect run', () => {
	assert.equal(solveMessage({ name: 'Asha', seconds: 134 }), 'Asha cracked the puzzle in 2:14');
	assert.equal(solveMessage({ name: 'Asha', seconds: 134, perfect: true, date: '2026-12-21' }),
		'Asha cracked the puzzle (2026-12-21) in 2:14 ★ perfect');
	assert.equal(solveMessage({ name: '  ', seconds: 5 }), 'A player cracked the puzzle in 0:05');
});

test('nothing is sent unless both settings are there', async () => {
	assert.equal(configured({}), false);
	assert.equal(configured({ CLIQ_BOT_URL: 'x' }), false);
	let called = false;
	assert.equal(await notifySolve({ name: 'A', seconds: 1 }, { env: {}, fetchImpl: async () => { called = true; } }), false);
	assert.equal(called, false);
});

test('it posts the text and the recipient to the bot address', async () => {
	let seen;
	const ok = await notifySolve({ name: 'Asha', seconds: 134 }, {
		env, fetchImpl: async (url, init) => { seen = { url, init }; return { ok: true }; }
	});
	assert.equal(ok, true);
	assert.equal(seen.url, env.CLIQ_BOT_URL);
	assert.equal(seen.init.method, 'POST');
	assert.deepEqual(JSON.parse(seen.init.body), { text: 'Asha cracked the puzzle in 2:14', userids: 'admin@example.com' });
});

test('a failing or erroring Cliq is swallowed', async () => {
	assert.equal(await notifySolve({ name: 'A', seconds: 1 }, { env, fetchImpl: async () => ({ ok: false }) }), false);
	assert.equal(await notifySolve({ name: 'A', seconds: 1 }, { env, fetchImpl: async () => { throw new Error('down'); } }), false);
});
