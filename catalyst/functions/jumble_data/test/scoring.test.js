'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { scoreRun, playerRows } = require('../index');
const { cleanAbout, aboutProblem } = require('../lib/profile');

const run = (extra) => scoreRun({
	answers: ['MUSTY', 'NIFTY'],
	finalAnswer: 'MY',
	played: { words: [{ letters: 'MUSTY' }, { letters: 'NIFTY' }], finalLetters: 'MY' },
	serverHints: {},
	seconds: 200,
	...extra
});

test('solved on its day, a puzzle earns full points', () => {
	const score = run();
	assert.equal(score.basePoints, 70);
	assert.equal(score.totalPoints, 70);
	assert.equal(score.latePenalty, 0);
});

test('solved for the first time on a later day, it earns half', () => {
	const score = run({ late: true });
	assert.equal(score.totalPoints, 35);
	assert.equal(score.latePenalty, 35);
	// The speed multiplier still counts, before halving.
	const fast = run({ late: true, seconds: 50 });
	assert.equal(fast.totalPoints, 175);
	assert.equal(fast.wordPoints + fast.finalAnswerPoints + fast.timeBonus - fast.latePenalty, fast.totalPoints);
});

test('an odd total is halved downward', () => {
	const score = run({ late: true, played: { words: [{ letters: 'MUSTY' }, { letters: 'NIFTY', revealed: true }], finalLetters: 'MY' } });
	assert.equal(score.basePoints, 50);
	assert.equal(run({ late: true, answers: ['MUSTY', 'NIFTY'], played: { words: [{ letters: 'MUSTY', hintsUsed: 1 }, { letters: 'NIFTY', revealed: true }], finalLetters: 'X' } }).totalPoints, 7);
});

test('showing the answers earns nothing', () => {
	const score = run({ played: { words: [{ letters: 'MUSTY', revealed: true }, { letters: 'NIFTY', revealed: true }], finalLetters: 'MY' }, late: true });
	assert.equal(score.wordPoints, 0);
	const all = run({ played: { words: [{ letters: 'MUSTY', revealed: true }, { letters: 'NIFTY', revealed: true }], finalLetters: 'MY', finalRevealed: true } });
	assert.equal(all.totalPoints, 0);
});

test('About me is tidied and kept short', () => {
	assert.equal(cleanAbout('  Hi!\r\n\r\n\r\n\r\nI like puzzles.  \n '), 'Hi!\n\nI like puzzles.');
	assert.equal(cleanAbout('a\u0007b'), 'ab');
	assert.equal(aboutProblem('x'.repeat(300)), null);
	assert.match(aboutProblem('x'.repeat(301)), /300 characters/);
});

test('the admin player list joins accounts with their totals, most points first', () => {
	const rows = playerRows(
		[
			{ ROWID: '1', Username: 'otter_7', Name: 'Asha', CREATEDTIME: '2026-11-05 17:19:00:123' },
			{ ROWID: '2', Username: '', Name: 'Ravi', CREATEDTIME: '2026-11-10 09:00:00:000' },
			{ ROWID: '3', Username: 'newbie', CREATEDTIME: '2026-11-20 10:00:00:000' }
		],
		[{ UserId: '2', TotalPoints: '420', PuzzlesCompleted: '6' }, { UserId: '1', TotalPoints: '150', PuzzlesCompleted: '3' }]
	);
	assert.deepEqual(rows, [
		{ name: 'Ravi', since: '2026-11-10', games: 6, points: 420 },
		{ name: 'otter_7', since: '2026-11-05', games: 3, points: 150 },
		{ name: 'newbie', since: '2026-11-20', games: 0, points: 0 }
	]);
});

test('a peek at the cartoon before the words adds 30 seconds to the time', () => {
	const fast = run({ seconds: 55 });
	assert.equal(fast.multiplier, 5);
	const peeked = run({ seconds: 55, played: { words: [{ letters: 'MUSTY' }, { letters: 'NIFTY' }], finalLetters: 'MY', cartoonPeek: true } });
	assert.equal(peeked.seconds, 85);
	assert.equal(peeked.multiplier, 4);
	assert.equal(peeked.perfect, false);
});

test('the perfect champion: words first, no peek, shuffle, hint or reveal, in time, on its day', () => {
	const played = (extra) => ({ words: [{ letters: 'MUSTY' }, { letters: 'NIFTY' }], finalLetters: 'MY', ...extra });
	assert.equal(run().perfect, true);
	assert.equal(run({ played: played({ shuffles: 1 }) }).perfect, false);
	assert.equal(run({ played: played({ timedOut: true }) }).perfect, false);
	assert.equal(run({ played: played({ finalRevealed: true }) }).perfect, false);
	assert.equal(run({ played: { ...played(), words: [{ letters: 'MUSTY', hintsUsed: 1 }, { letters: 'NIFTY' }] } }).perfect, false);
	assert.equal(run({ serverHints: { 2: 1 } }).perfect, false);
	assert.equal(run({ late: true }).perfect, false);
	assert.equal(run({ played: played({ finalLetters: 'YM' }) }).perfect, false);
});

test('an avatar is one of the animal faces, or nothing', () => {
	const { cleanAvatar, AVATARS } = require('../lib/profile');
	assert.equal(cleanAvatar('🦊'), '🦊');
	assert.equal(cleanAvatar(' 🐼 '), '🐼');
	assert.equal(cleanAvatar('<script>'), '');
	assert.ok(AVATARS.length >= 12);
});

test('each shuffle takes 2 points off, before the multiplier, at most 10', () => {
	const played = (shuffles) => ({ words: [{ letters: 'MUSTY' }, { letters: 'NIFTY' }], finalLetters: 'MY', shuffles, shuffleCost: true });
	const none = run({ played: played(0) });
	assert.equal(none.shufflePenalty, 0);
	const two = run({ played: played(2) });
	assert.equal(two.shufflePenalty, 4);
	assert.equal(two.basePoints, none.basePoints - 4);
	assert.equal(two.totalPoints, (none.basePoints - 4) * two.multiplier);
	assert.equal(run({ played: played(40) }).shufflePenalty, 10);
	assert.equal(two.perfect, false);
	// An app that never told the player (Android 1.38.0) is not charged, but
	// a shuffle still rules out the perfect run.
	const untold = run({ played: { ...played(3), shuffleCost: undefined } });
	assert.equal(untold.shufflePenalty, 0);
	assert.equal(untold.perfect, false);
});

test('seeing the full cartoon takes 8 points off, before the multiplier, once', () => {
	const played = (extra) => ({ words: [{ letters: 'MUSTY' }, { letters: 'NIFTY' }], finalLetters: 'MY', ...extra });
	const none = run({ played: played({}) });
	const peek = run({ played: played({ cartoonPeek: true, peekCost: true }) });
	assert.equal(peek.peekPenalty, 8);
	assert.equal(peek.basePoints, none.basePoints - 8);
	assert.equal(peek.seconds, 200, 'no time added any more');
	assert.equal(peek.totalPoints, (none.basePoints - 8) * peek.multiplier);
	assert.equal(peek.perfect, false);
	// An older app, which only says it peeked, still pays in seconds.
	const old = run({ seconds: 50, played: played({ cartoonPeek: true }) });
	assert.equal(old.peekPenalty, 0);
	assert.equal(old.seconds, 80);
	// Never below nothing.
	const nothing = run({ played: { words: [{ letters: 'X', revealed: true }, { letters: 'Y', revealed: true }], finalLetters: 'Z', cartoonPeek: true, peekCost: true } });
	assert.equal(nothing.peekPenalty, 0);
	assert.equal(nothing.totalPoints, 0);
});
