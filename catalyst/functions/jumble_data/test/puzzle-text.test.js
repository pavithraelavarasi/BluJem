'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { parsePuzzleText, ungarbleBoxes } = require('../lib/puzzle-text');

// □ pasted into the iPhone simulator from a Mac arrives as ‚ñ° (its UTF-8
// bytes read as Mac Roman); from some Windows apps as â–¡.
const MAC = '‚ñ°';
const WIN = 'â–¡';

test('garbled boxes from a Mac or Windows paste turn back into boxes', () => {
	assert.equal(ungarbleBoxes(`${MAC}${MAC} ${WIN}`), '□□ □');
	assert.equal(ungarbleBoxes('aDRra'), 'aDRra');
});

test('a puzzle pasted with garbled boxes reads the same as with real ones', () => {
	const words = 'FiWE\nDUgYa\n\nWORsRo\nEMoonse\n';
	const garbled = parsePuzzleText(`${words}${MAC.repeat(3)} ${MAC.repeat(3)}, ${MAC.repeat(2)}\n${MAC.repeat(4)}`, 4);
	const clean = parsePuzzleText(`${words}□□□ □□□, □□\n□□□□`, 4);
	assert.deepEqual(garbled.pattern, clean.pattern);
	assert.equal(garbled.pattern.boxes, 12);
});

const { onlyBoxes, cleanPattern, cleanFinalAnswer } = require('../lib/puzzle-text');

test('a label before the answer boxes is ignored; gaps and punctuation stay', () => {
	assert.equal(onlyBoxes('Final answer: □ □□□□□□□□ □□□□□□'), '□ □□□□□□□□ □□□□□□');
	assert.equal(onlyBoxes('"□□□ □□□, □□!"'), '"□□□ □□□, □□!"');
	assert.equal(onlyBoxes('Answer - □□□-□□□ (6 letters)'), '□□□-□□□');
	assert.equal(onlyBoxes('Final answer: “□□” □□□□□□□□□□□'), '“□□” □□□□□□□□□□□');
	assert.equal(onlyBoxes('Answer: "□□□" blah'), '"□□□"');
	const p = parsePuzzleText('UNno\nYLsyl\nhITnLP\nglUdBOl\nFinal answer: □□□□□ □□ □□□□', 4);
	assert.equal(p.pattern.text, '□□□□□ □□ □□□□');
	assert.deepEqual(p.pattern.groups, [5, 2, 4]);
});

test('puzzles saved with a label read back with only the boxes and the answer', () => {
	assert.equal(cleanPattern('Final answer: □□□□□ □□□□'), '□□□□□ □□□□');
	assert.equal(cleanPattern('□□□-□□□-\n□□□'), '□□□-□□□-\n□□□');
	assert.equal(cleanFinalAnswer('Final answer: A BACKSEAT DRIVER'), 'A BACKSEAT DRIVER');
	assert.equal(cleanFinalAnswer("A BIRD'S-EYE VIEW"), "A BIRD'S-EYE VIEW");
});
