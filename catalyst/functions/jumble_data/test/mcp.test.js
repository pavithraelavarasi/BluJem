'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { handleRpc, uploadBody, toolText, fileLink, TOOLS } = require('../lib/mcp');

const tools = {
	upload: async () => toolText('saved'),
	list: async () => toolText('list'),
	get: async () => toolText('one')
};
const rpc = (method, params, id = 1) => handleRpc({ jsonrpc: '2.0', id, method, params }, tools);

test('initialize answers with the protocol and the tools capability', async () => {
	const r = await rpc('initialize', { protocolVersion: '2025-03-26' });
	assert.equal(r.result.protocolVersion, '2025-03-26');
	assert.ok(r.result.capabilities.tools);
	assert.equal((await rpc('initialize', { protocolVersion: '1999-01-01' })).result.protocolVersion, '2025-06-18');
});

test('a notification gets no answer', async () => {
	assert.equal(await handleRpc({ jsonrpc: '2.0', method: 'notifications/initialized' }, tools), null);
});

test('tools/list offers upload, list and get, and never a publish tool', async () => {
	const names = (await rpc('tools/list')).result.tools.map((t) => t.name);
	assert.deepEqual(names, ['upload_puzzle', 'list_puzzles', 'get_puzzle']);
	assert.ok(!TOOLS.some((t) => /publish|delete/.test(t.name)));
	assert.deepEqual(TOOLS[0]._meta['openai/fileParams'], ['cartoon', 'wordless']);
});

test('tools/call runs the tool; unknown tools and methods are errors', async () => {
	assert.equal((await rpc('tools/call', { name: 'list_puzzles', arguments: {} })).result.content[0].text, 'list');
	assert.equal((await rpc('tools/call', { name: 'nope' })).error.code, -32602);
	assert.equal((await rpc('resources/list')).error.code, -32601);
});

test('a tool that throws becomes an error result, not a crash', async () => {
	const r = await handleRpc({ jsonrpc: '2.0', id: 3, method: 'tools/call', params: { name: 'get_puzzle' } }, { ...tools, get: async () => { throw new Error('boom'); } });
	assert.equal(r.result.isError, true);
	assert.ok(!JSON.stringify(r).includes('boom'));
});

test('upload arguments become the draft body, with the pictures as ChatGPT links', () => {
	const body = uploadBody({
		date: '2026-12-30', slot: 'night', text: 'x', words: ['a'], final: 'ab', clue: 'c', quip: 'q',
		cartoon: { download_url: 'https://files.oaiusercontent.com/a', file_id: 'f1' },
		wordless: 'https://files.oaiusercontent.com/b'
	});
	assert.deepEqual(body.answers, { words: ['a'], final: 'ab' });
	assert.deepEqual(body.openaiFileIdRefs.map((r) => r.download_link), ['https://files.oaiusercontent.com/a', 'https://files.oaiusercontent.com/b']);
	assert.equal(fileLink(null), null);
});
