'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { cleanText, splitKind, allowed, interpret, receipt } = require('../lib/cliq-inbox');

const env = { CLIQ_INBOX_ALLOW: 'Raj@zoho.com, pavi@zoho.com' };

test('the bot mention is stripped and spaces tidied', () => {
	assert.equal(cleanText('@BluJemChat   the hint  pill overlaps'), 'the hint pill overlaps');
	assert.equal(cleanText('{@1234567|BluJemChat} please fix'), 'please fix');
});

test('long text is capped', () => {
	assert.equal(cleanText('a'.repeat(5000)).length, 2000);
});

test('a bug/todo/feature prefix sets the kind', () => {
	assert.deepEqual(splitKind('Bug: pill overlaps'), { kind: 'bug', text: 'pill overlaps' });
	assert.deepEqual(splitKind('feature - dark mode'), { kind: 'feature', text: 'dark mode' });
	assert.deepEqual(splitKind('pill overlaps'), { kind: '', text: 'pill overlaps' });
});

test('only listed senders are allowed, case-insensitively; unset allows nobody', () => {
	assert.deepEqual([...allowed(env)], ['raj@zoho.com', 'pavi@zoho.com']);
	assert.equal(allowed({}).size, 0);
});

test('an unlisted sender is ignored and nothing is saved', () => {
	const out = interpret({ sender: 'stranger@x.com', text: '@BluJemChat bug: x' }, env);
	assert.ok(out.ignore);
	assert.equal(out.row, undefined);
	assert.ok(interpret({ sender: 'raj@zoho.com', text: 'x' }, {}).ignore);
});

test('an allowed sender with text becomes a new row', () => {
	const out = interpret({ sender: 'RAJ@zoho.com', name: 'Raj', text: '@BluJemChat bug: pill overlaps', messageId: 'm1' }, env);
	assert.deepEqual(out.row, {
		Sender: 'raj@zoho.com', SenderName: 'Raj', Text: 'pill overlaps', Kind: 'bug', Status: 'new', MessageId: 'm1'
	});
	assert.equal(receipt(out.row, 12), 'Got it, logged as bug #12. ✅');
});

test('a mention with no text asks what to add', () => {
	assert.ok(interpret({ sender: 'raj@zoho.com', text: '@BluJemChat' }, env).ignore.includes('Tell me'));
});
