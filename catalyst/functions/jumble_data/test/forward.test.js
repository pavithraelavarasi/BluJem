'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('http');
const { Readable } = require('stream');
const { forward, forwardUrl, passedHeaders } = require('../lib/forward');

test('a request keeps its path and query in the new project', () => {
	const base = 'https://new.example/x';
	assert.equal(forwardUrl(base, 'jumble_data', '/server/jumble_data/execute/puzzles/list'), 'https://new.example/x/server/jumble_data/execute/puzzles/list');
	assert.equal(forwardUrl(base, 'jumble_data', '/execute/cron/notify?key=abc'), 'https://new.example/x/server/jumble_data/execute/cron/notify?key=abc');
	assert.equal(forwardUrl(base, 'jumble_data', '/upload'), 'https://new.example/x/server/jumble_data/upload');
});

test('the player token goes on; a Zoho OAuth token for the old project does not', () => {
	const h = passedHeaders({ headers: { 'x-jumble-token': 't', authorization: 'Zoho-oauthtoken 1000.abc', cookie: 'c', 'content-type': 'application/json' } });
	assert.deepEqual(h, { 'content-type': 'application/json', 'x-jumble-token': 't' });
	assert.equal(passedHeaders({ headers: { authorization: 'Bearer k' } }).authorization, 'Bearer k');
});

test('off without FORWARD_TO', async () => {
	delete process.env.FORWARD_TO;
	assert.equal(await forward({ method: 'GET', url: '/x', headers: {} }, {}, 'jumble_data'), false);
});

test('sends the body on and pipes the answer back, status and all', async () => {
	let seen;
	const server = http.createServer((req, res) => {
		let body = '';
		req.on('data', (c) => { body += c; });
		req.on('end', () => {
			seen = { url: req.url, body, token: req.headers['x-jumble-token'] };
			res.writeHead(201, { 'Content-Type': 'application/json' });
			res.end(JSON.stringify({ ok: true }));
		});
	});
	await new Promise((r) => server.listen(0, r));
	process.env.FORWARD_TO = `http://127.0.0.1:${server.address().port}`;
	const req = Object.assign(Readable.from([Buffer.from('{"a":1}')]), {
		method: 'POST', url: '/server/jumble_data/execute/scores/submit', headers: { 'x-jumble-token': 'tok', 'content-type': 'application/json' }
	});
	const out = { chunks: [] };
	const done = new Promise((resolve) => {
		out.writeHead = (status, headers) => { out.status = status; out.headers = headers; };
		out.write = (c) => { out.chunks.push(Buffer.from(c)); return true; };
		out.end = (c) => { if (c) out.chunks.push(Buffer.from(c)); resolve(); };
		out.on = () => out; out.once = () => out; out.emit = () => true; out.removeListener = () => out;
	});
	assert.equal(await forward(req, out, 'jumble_data'), true);
	await done;
	server.close();
	delete process.env.FORWARD_TO;
	assert.deepEqual(seen, { url: '/server/jumble_data/execute/scores/submit', body: '{"a":1}', token: 'tok' });
	assert.equal(out.status, 201);
	assert.equal(Buffer.concat(out.chunks).toString(), '{"ok":true}');
});

test('a redirect keeps its Location, so the APK download still reaches the file', async () => {
	const server = http.createServer((req, res) => {
		res.writeHead(302, { Location: 'https://files.example/BluJem.apk?sig=1' });
		res.end();
	});
	await new Promise((r) => server.listen(0, r));
	process.env.FORWARD_TO = `http://127.0.0.1:${server.address().port}`;
	const req = Object.assign(Readable.from([]), { method: 'GET', url: '/server/blujem_daily/execute/download-apk', headers: {} });
	const out = { chunks: [] };
	const done = new Promise((resolve) => {
		out.writeHead = (status, headers) => { out.status = status; out.headers = headers; };
		out.write = () => true;
		out.end = () => resolve();
		out.on = () => out; out.once = () => out; out.emit = () => true; out.removeListener = () => out;
	});
	assert.equal(await forward(req, out, 'blujem_daily'), true);
	await done;
	server.close();
	delete process.env.FORWARD_TO;
	assert.equal(out.status, 302);
	assert.equal(out.headers.Location, 'https://files.example/BluJem.apk?sig=1');
});
