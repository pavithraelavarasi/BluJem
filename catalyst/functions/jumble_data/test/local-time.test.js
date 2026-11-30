'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { openSomewhereAt, isOutSomewhere, playerDate, publishAt } = require('../lib/slots');

const H = 3600 * 1000;

test('a timed puzzle is handed out when its slot time reaches UTC+14', () => {
	const row = { PublishDate: '2026-11-28', Slot: 'night', PublishAt: publishAt('2026-11-28', 'night') };
	assert.equal(openSomewhereAt(row), Date.UTC(2026, 10, 28, 21) - 14 * H);
	// 8.5 hours before India's 9 PM, and well before New York's.
	assert.equal(publishAt('2026-11-28', 'night') - openSomewhereAt(row), 8.5 * H);
	assert.equal(isOutSomewhere(row, openSomewhereAt(row) - 1), false);
	assert.equal(isOutSomewhere(row, openSomewhereAt(row)), true);
});

test('a morning puzzle published late is out from the moment it was published', () => {
	const published = Date.UTC(2026, 10, 28, 6, 12, 7); // 11:42 in India
	const row = { PublishDate: '2026-11-28', Slot: 'morning', PublishAt: published };
	assert.equal(openSomewhereAt(row), published);
	const early = { PublishDate: '2026-11-28', Slot: 'morning', PublishAt: publishAt('2026-11-28', 'morning') };
	assert.equal(openSomewhereAt(early), Date.UTC(2026, 10, 28, 9) - 14 * H);
});

test("late points go by the player's own date; older apps by India's", () => {
	const now = Date.UTC(2026, 10, 29, 2, 0); // 7:30 AM on the 29th in India, 9 PM on the 28th in New York
	assert.equal(playerDate(now, -300), '2026-11-28');
	assert.equal(playerDate(now, 330), '2026-11-29');
	assert.equal(playerDate(now, undefined), '2026-11-29');
	assert.equal(playerDate(now, -9999), playerDate(now, -720));
});
