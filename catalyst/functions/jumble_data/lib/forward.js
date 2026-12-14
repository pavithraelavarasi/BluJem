'use strict';

/**
 * After the move to the Jambav org (docs/MOVE_TO_JAMBAV.md), the old project
 * sends every request on to the same function in the new project and hands
 * back its answer, so apps not yet updated keep working with the same data.
 *
 * Off unless FORWARD_TO is set (the new project's base address, set in the
 * old project only). The same file is kept in jumble_auth/lib, jumble_ai/lib,
 * jumble_data/lib and blujem_daily/lib.
 */

const { Readable } = require('stream');

/** Headers worth passing on. A Zoho OAuth token is not: it belongs to the old project. */
const PASS = ['content-type', 'accept', 'user-agent', 'x-jumble-token', 'x-cron-key', 'x-blujem-key', 'x-forward-key'];

/** The new project's address; anything that is not a web address (such as "off") turns forwarding off. */
function target() {
	const t = String(process.env.FORWARD_TO || '').trim().replace(/\/+$/, '');
	return /^https?:\/\//.test(t) ? t : '';
}

/** The request body, as sent. */
function rawBody(req) {
	if (Buffer.isBuffer(req.body)) return Promise.resolve(req.body);
	if (typeof req.body === 'string') return Promise.resolve(Buffer.from(req.body));
	if (req.body && typeof req.body === 'object') return Promise.resolve(Buffer.from(JSON.stringify(req.body)));
	return new Promise((resolve, reject) => {
		const chunks = [];
		req.on('data', (c) => chunks.push(Buffer.from(c)));
		req.on('end', () => resolve(Buffer.concat(chunks)));
		req.on('error', reject);
	});
}

/** Where [reqUrl], made to function [fn] here, goes in the new project. */
function forwardUrl(base, fn, reqUrl) {
	const url = new URL(reqUrl, 'https://localhost');
	let rest = url.pathname;
	const marker = `/server/${fn}`;
	const at = rest.indexOf(marker);
	if (at >= 0) rest = rest.slice(at + marker.length);
	if (!rest.startsWith('/')) rest = `/${rest}`;
	return `${base}/server/${fn}${rest}${url.search}`;
}

function passedHeaders(req) {
	const out = {};
	for (const h of PASS) if (req.headers[h]) out[h] = req.headers[h];
	const auth = String(req.headers.authorization || '');
	if (auth && !/^zoho-oauthtoken/i.test(auth)) out.authorization = auth;
	return out;
}

/** Sends [req] on and pipes the answer back. False when forwarding is off. */
async function forward(req, res, fn, body) {
	const base = target();
	if (!base) return false;
	const method = req.method || 'GET';
	const send = method === 'GET' || method === 'HEAD' ? undefined : (body !== undefined ? body : await rawBody(req));
	const reply = await fetch(forwardUrl(base, fn, req.url), { method, headers: passedHeaders(req), body: send, redirect: 'manual' });
	const headers = { 'Content-Type': reply.headers.get('content-type') || 'application/octet-stream' };
	const cache = reply.headers.get('cache-control');
	if (cache) headers['Cache-Control'] = cache;
	// A redirect (the APK download sends the phone to a signed link) is useless
	// without where to go: Chrome shows ERR_INVALID_RESPONSE.
	const where = reply.headers.get('location');
	if (where) headers.Location = where;
	res.writeHead(reply.status, headers);
	if (reply.body) Readable.fromWeb(reply.body).pipe(res);
	else res.end();
	return true;
}

/** Posts JSON to function [fn] in the new project; the parsed answer and status. */
async function postNew(fn, route, body, headers = {}) {
	const reply = await fetch(`${target()}/server/${fn}/execute/${route}`, {
		method: 'POST',
		headers: { 'Content-Type': 'application/json', ...headers },
		body: JSON.stringify(body)
	});
	let json = {};
	try { json = await reply.json(); } catch (e) {}
	return { status: reply.status, json };
}

module.exports = { forward, forwardUrl, passedHeaders, postNew, enabled: () => Boolean(target()) };
