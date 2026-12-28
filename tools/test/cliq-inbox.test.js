'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const inbox = require('../lib/cliq-inbox');

const env = {
	CLIQ_READ_CLIENT_ID: 'id', CLIQ_READ_CLIENT_SECRET: 'secret', CLIQ_READ_REFRESH_TOKEN: 'refresh',
	CLIQ_CHANNEL_NAME: 'JP - BluJem', CLIQ_INBOX_ALLOW: '111, 222'
};
const msg = (id, sender, content, time, type = 'text') => ({ id, type, time, content, sender: { id: sender, name: `User ${sender}` } });

test('text is tidied and capped; a prefix sets the kind', () => {
	assert.equal(inbox.cleanText('  the   hint\npill  '), 'the hint pill');
	assert.equal(inbox.cleanText('a'.repeat(5000)).length, 2000);
	assert.deepEqual(inbox.splitKind('Bug: pill overlaps'), { kind: 'bug', text: 'pill overlaps' });
	assert.deepEqual(inbox.splitKind('feature - dark mode'), { kind: 'feature', text: 'dark mode' });
	assert.deepEqual(inbox.splitKind('pill overlaps'), { kind: '', text: 'pill overlaps' });
});

test('the allowlist is ids; unset allows nobody', () => {
	assert.deepEqual([...inbox.allowed(env)], ['111', '222']);
	assert.equal(inbox.allowed({}).size, 0);
});

test('configured only when every reading setting is present', () => {
	assert.equal(inbox.configured(env), true);
	assert.equal(inbox.configured({ ...env, CLIQ_READ_REFRESH_TOKEN: '' }), false);
});

test('only allowed senders are kept, oldest first; the rest are only listed by name', () => {
	const out = inbox.interpret([
		msg('m2', '222', 'todo: second', 2000),
		msg('m1', '111', 'bug: first', 1000),
		msg('m3', '999', 'lunch?', 1500)
	], { allow: inbox.allowed(env) });
	assert.deepEqual(out.rows.map((r) => [r.MessageId, r.Kind, r.Text, r.SentAt]), [
		['m1', 'bug', 'first', 1000], ['m2', 'todo', 'second', 2000]
	]);
	assert.deepEqual(out.seen, [{ id: '999', name: 'User 999' }]);
	assert.ok(!JSON.stringify(out.rows).includes('lunch'));
});

test('files, empty text and already-known messages are skipped', () => {
	const out = inbox.interpret([
		msg('a', '111', { file: { name: 'x.png' } }, 1, 'file'),
		msg('b', '111', '   ', 2),
		msg('c', '111', 'already', 3),
		msg('d', '111', { text: 'object text' }, 4)
	], { allow: inbox.allowed(env), known: new Set(['c']) });
	assert.deepEqual(out.rows.map((r) => r.MessageId), ['d']);
	assert.equal(out.rows[0].Text, 'object text');
});

test('startFrom: just after the newest kept message, else the look-back window', () => {
	assert.equal(inbox.startFrom(5000, {}, 10 ** 12), 5001);
	assert.equal(inbox.startFrom(0, {}, 10 ** 12), 10 ** 12 - 24 * 3600 * 1000);
	assert.equal(inbox.startFrom(0, { CLIQ_INBOX_START_HOURS: '2' }, 10 ** 12), 10 ** 12 - 2 * 3600 * 1000);
});

test('fetchMessages: refreshes the token, finds the channel, reads its messages', async () => {
	const calls = [];
	const fake = async (url, init = {}) => {
		calls.push({ url: String(url), auth: init.headers?.Authorization, body: String(init.body || '') });
		const json = (o) => ({ ok: true, status: 200, text: async () => JSON.stringify(o) });
		if (String(url).includes('/oauth/v2/token')) return json({ access_token: 'tok' });
		if (String(url).includes('/api/v2/channels?')) return json({ channels: [{ name: '#JP - BluJem', unique_name: 'jpblujem', chat_id: 'CT_1' }] });
		if (String(url).includes('/api/v2/chats/CT_1/messages')) return json({ data: [msg('m1', '111', 'hi', 9)] });
		throw new Error(`unexpected ${url}`);
	};
	const out = await inbox.fetchMessages(env, fake, 1234);
	assert.equal(out.length, 1);
	assert.ok(calls[0].url.startsWith('https://accounts.zoho.in/oauth/v2/token'));
	assert.ok(calls[0].body.includes('grant_type=refresh_token'));
	assert.equal(calls[2].auth, 'Zoho-oauthtoken tok');
	assert.ok(calls[2].url.includes('fromtime=1234'));
});

test('a Cliq error surfaces as an error, never a half result', async () => {
	const bad = async () => ({ ok: false, status: 401, text: async () => '{}' });
	await assert.rejects(() => inbox.fetchMessages({ ...env, CLIQ_CHANNEL_NAME: 'Other' }, bad, 0), /401/);
});

test('"*" keeps text from everyone who posts', () => {
	const out = inbox.interpret([msg('a', '1', 'hello', 1), msg('b', '2', 'bug: x', 2)], { allow: inbox.allowed({ CLIQ_INBOX_ALLOW: '*' }) });
	assert.deepEqual(out.rows.map((r) => r.MessageId), ['a', 'b']);
	assert.deepEqual(out.seen, []);
});
