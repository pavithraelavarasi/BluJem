'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { clock, prettyDate, solvePayload, configured, notifySolve } = require('../lib/cliq');

const env = { CLIQ_BOT_URL: 'https://cliq.example/bot?zapikey=secret', CLIQ_USER: 'admin@example.com' };

test('the time reads as minutes and seconds', () => {
	assert.equal(clock(134), '2:14');
	assert.equal(clock(59), '0:59');
	assert.equal(clock(600), '10:00');
	assert.equal(clock(null), '0:00');
});

test('dates read as day, month, year', () => {
	assert.equal(prettyDate('2026-12-19'), '19 Dec 2026');
	assert.equal(prettyDate('2026-01-05'), '5 Jan 2026');
	assert.equal(prettyDate(''), '');
});

test('the card names the puzzle, time, result and points', () => {
	const p = solvePayload({ name: 'Asha', seconds: 64, perfect: true, points: 142.4, date: '2026-12-19', slot: 'evening', slotLabel: 'Afternoon' });
	assert.equal(p.text, 'Asha cracked it! Afternoon puzzle, 1:04, perfect');
	assert.deepEqual(p.card, { title: '☀️ BluJem · Afternoon puzzle', theme: 'modern-inline' });
	assert.deepEqual(p.slides[1].data, [
		{ '⏱ Time': '1:04' }, { Result: '⭐ Perfect' }, { '🏆 Points': '142' }, { '📅 Sheet': '19 Dec 2026' }
	]);
});

test('a plain solve says Solved, and a missing slot or points does not break it', () => {
	const p = solvePayload({ name: '  ', seconds: 134 });
	assert.equal(p.text, 'A player cracked it! Puzzle, 2:14');
	assert.equal(p.card.title, '🧩 BluJem · Puzzle');
	assert.deepEqual(p.slides[1].data, [{ '⏱ Time': '2:14' }, { Result: 'Solved' }]);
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
	const sent = JSON.parse(seen.init.body);
	assert.equal(sent.userids, 'admin@example.com');
	assert.equal(sent.text, 'Asha cracked it! Puzzle, 2:14');
	assert.equal(sent.card.theme, 'modern-inline');
});

test('a failing or erroring Cliq is swallowed', async () => {
	assert.equal(await notifySolve({ name: 'A', seconds: 1 }, { env, fetchImpl: async () => ({ ok: false }) }), false);
	assert.equal(await notifySolve({ name: 'A', seconds: 1 }, { env, fetchImpl: async () => { throw new Error('down'); } }), false);
});

test('a solve after the time was up says practice mode, not the hours', () => {
	const p = solvePayload({ name: 'Asha', seconds: 18429, practice: true, points: 54, slotLabel: 'Night' });
	assert.ok(!JSON.stringify(p).includes('307'));
	assert.match(p.text, /practice mode/);
	assert.deepEqual(p.slides[1].data[0], { '⏱ Time': 'Time was up' });
	assert.deepEqual(p.slides[1].data[1], { 'Result': 'Solved in practice mode' });
});
