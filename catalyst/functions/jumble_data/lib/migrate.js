'use strict';

/**
 * The copy from the old (Pavithra org) project to the Jambav org project
 * (docs/MOVE_TO_JAMBAV.md). Server to server: the data never leaves Catalyst.
 *
 * Both sides need MIGRATE_KEY (the same long random value, never in git).
 *  - The old project is the source: it answers migrate/rows, migrate/objects
 *    and migrate/object, read only.
 *  - The new project is the target (MIGRATE_FROM is set there): migrate/pull-rows
 *    and migrate/pull-objects fetch one page from the source and save it,
 *    giving players their new ids. Each call does one page and says where
 *    the next starts, so it can be run again (the final copy) safely.
 *
 * Remove this file and its route once the move is finished.
 */

const crypto = require('crypto');
const { Readable } = require('stream');

const TABLES = ['Users', 'Puzzles', 'PuzzleCompletions', 'PuzzleScores', 'UserScores'];
const SYSTEM = new Set(['ROWID', 'CREATORID', 'CREATEDTIME', 'MODIFIEDTIME']);
const PAGE = 200;
const OBJECT_PAGE = 15;

/** How a row in each table is recognised again on a second copy. */
const NATURAL = {
	Users: (r) => (promoting() ? idsIn(r.OldId).pop() : String(r.OldId)),
	Puzzles: (r) => String(r.PuzzleId),
	PuzzleCompletions: (r) => `${r.UserId}|${r.PuzzleId}`,
	PuzzleScores: (r) => `${r.UserId}|${r.PuzzleId}`,
	UserScores: (r) => String(r.UserId)
};

/**
 * Copying Development to Production (MIGRATE_PROMOTE is "true" on the target):
 * a player's id changes again, so Users.OldId keeps every earlier id as a
 * list, "oldOrg|development" (just "development" for a player who joined
 * after the first move), and any one of them finds the player.
 */
const promoting = () => String(process.env.MIGRATE_PROMOTE || '').trim().toLowerCase() === 'true';

/** The earlier ids listed in a Users.OldId. */
const idsIn = (oldId) => String(oldId || '').split('|').filter(Boolean);

const quote = (value) => String(value).replace(/'/g, "''");

function keyOk(req) {
	const want = String(process.env.MIGRATE_KEY || '');
	const got = String(req.headers['x-migrate-key'] || '');
	if (want.length < 32 || got.length !== want.length) return false;
	return crypto.timingSafeEqual(Buffer.from(got), Buffer.from(want));
}

/** The buckets the source lets the target read: "blujem,blujem-sources". */
const sourceBuckets = () => String(process.env.MIGRATE_SOURCE_BUCKETS || '').split(',').map((s) => s.trim()).filter(Boolean);

/** The copy runs only while MIGRATE_FROM is the old project's address ("off" ends it). */
const isTarget = () => /^https?:\/\//.test(String(process.env.MIGRATE_FROM || '').trim());

/** "blujem:blujem-jambav,blujem-sources:blujem-jambav-sources" as a map. */
function bucketMap() {
	const map = {};
	String(process.env.MIGRATE_BUCKETS || '').split(',').forEach((pair) => {
		const [from, to] = pair.split(':').map((s) => s.trim());
		if (from && to) map[from] = to;
	});
	return map;
}

/** Catalyst's "2026-11-05 16:47:12:123" (project time, India) as epoch millis. */
function createdMillis(value) {
	const m = /^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)/.exec(String(value || ''));
	if (!m) return null;
	return Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +m[6]) - 5.5 * 3600e3;
}

/** A source row as it is saved in the target: no system columns, no empties. */
function copyOf(table, row) {
	const out = {};
	for (const [k, v] of Object.entries(row)) {
		if (SYSTEM.has(k) || v === null || v === undefined || v === '') continue;
		out[k] = v;
	}
	if (table === 'Users') {
		if (promoting()) {
			// Keep the first move's id and the date the player joined; add this id.
			out.OldId = [...idsIn(row.OldId), String(row.ROWID)].join('|');
			return out;
		}
		out.OldId = String(row.ROWID);
		const joined = createdMillis(row.CREATEDTIME);
		if (joined) out.JoinedAt = joined;
	}
	return out;
}

/** The profile file of an old player id, under the new one. */
function renamedKey(key, idFor) {
	const m = /^profiles\/(\d+)\.json$/.exec(key);
	if (!m) return key;
	const id = idFor(m[1]);
	return id ? `profiles/${id}.json` : key;
}

// ------------------------------------------------------------------ source

async function sourceRows(app, body, sendJson, res) {
	const table = String(body.table || '');
	if (!TABLES.includes(table)) return sendJson(res, 400, { error: 'Unknown table.' });
	const start = Math.max(0, Number(body.start) || 0);
	const rows = (await app.zcql().executeZCQLQuery(
		`SELECT * FROM ${table} ORDER BY ROWID LIMIT ${start}, ${PAGE}`
	)).map((r) => r[table]).filter(Boolean);
	return sendJson(res, 200, { rows, next: rows.length < PAGE ? null : start + PAGE });
}

async function sourceObjects(app, body, sendJson, res) {
	const bucket = String(body.bucket || '');
	if (!sourceBuckets().includes(bucket)) return sendJson(res, 400, { error: 'Unknown bucket.' });
	const page = await app.stratus().bucket(bucket).listPagedObjects({
		maxKeys: String(Math.min(100, Number(body.max) || OBJECT_PAGE)),
		continuationToken: body.token || undefined
	});
	const objects = page.contents.map((o) => {
		const d = o.keyDetails || o;
		return { key: d.key, size: d.size, type: d.content_type };
	});
	return sendJson(res, 200, { objects, next: page.next_continuation_token || null });
}

async function sourceObject(app, body, sendJson, res) {
	const bucket = String(body.bucket || '');
	if (!sourceBuckets().includes(bucket)) return sendJson(res, 400, { error: 'Unknown bucket.' });
	const key = String(body.key || '');
	const b = app.stratus().bucket(bucket);
	const head = await b.headObject(key, { throwErr: false });
	if (!head) return sendJson(res, 404, { error: 'Not found.' });
	const stream = await b.getObject(key);
	res.writeHead(200, { 'Content-Type': 'application/octet-stream' });
	stream.pipe(res);
}

// ------------------------------------------------------------------ target

async function fromSource(route, body) {
	const res = await fetch(`${process.env.MIGRATE_FROM.replace(/\/+$/, '')}/${route}`, {
		method: 'POST',
		headers: { 'Content-Type': 'application/json', 'X-Migrate-Key': process.env.MIGRATE_KEY },
		body: JSON.stringify(body)
	});
	if (!res.ok) throw new Error(`Source ${route} failed (${res.status}): ${(await res.text()).slice(0, 200)}`);
	return route === 'migrate/object' ? Buffer.from(await res.arrayBuffer()) : res.json();
}

/** Every row of [query], 300 at a time. */
async function all(app, table, query) {
	const out = [];
	for (let start = 0; ; start += 300) {
		const page = (await app.zcql().executeZCQLQuery(`${query} LIMIT ${start}, 300`))
			.map((r) => r[table]).filter(Boolean);
		out.push(...page);
		if (page.length < 300) return out;
	}
}

const inList = (values) => [...new Set(values)].map((v) => `'${quote(v)}'`).join(', ');

/** Old player id -> new, for these old ids (any id in a player's OldId list). */
async function newIds(app, oldIds) {
	const map = new Map();
	if (!oldIds.length) return map;
	const wanted = new Set(oldIds.map(String));
	const rows = await all(app, 'Users', 'SELECT ROWID, OldId FROM Users');
	for (const r of rows) {
		for (const id of idsIn(r.OldId)) if (wanted.has(id)) map.set(id, String(r.ROWID));
	}
	return map;
}

/** This project's rows matching [copies] by their natural key: key -> ROWID. */
async function existing(app, table, copies) {
	if (!copies.length) return new Map();
	if (table === 'Users') {
		// By the id the source knows the player by (the last in the list).
		const rows = await all(app, 'Users', 'SELECT ROWID, OldId FROM Users');
		const byId = new Map();
		for (const r of rows) for (const id of idsIn(r.OldId)) byId.set(id, String(r.ROWID));
		return new Map(copies.map((c) => [NATURAL.Users(c), byId.get(NATURAL.Users(c))]).filter(([, id]) => id));
	}
	const where = table === 'Puzzles' ? `PuzzleId IN (${inList(copies.map((c) => c.PuzzleId))})`
		: `UserId IN (${inList(copies.map((c) => c.UserId))})`;
	const rows = await all(app, table, `SELECT * FROM ${table} WHERE ${where}`);
	return new Map(rows.map((r) => [NATURAL[table](r), String(r.ROWID)]));
}

async function pullRows(app, body, sendJson, res) {
	const table = String(body.table || '');
	if (!TABLES.includes(table)) return sendJson(res, 400, { error: 'Unknown table.' });
	const start = Math.max(0, Number(body.start) || 0);
	const page = await fromSource('migrate/rows', { table, start });

	let copies = page.rows.map((r) => copyOf(table, r));
	let orphans = 0;
	if (table !== 'Users' && table !== 'Puzzles') {
		const ids = await newIds(app, copies.map((c) => String(c.UserId)));
		copies = copies.map((c) => {
			const id = ids.get(String(c.UserId));
			if (!id) orphans++;
			return id ? { ...c, UserId: id } : c;
		});
	}
	const have = await existing(app, table, copies);
	const inserts = [];
	const updates = [];
	for (const c of copies) {
		const rowId = have.get(NATURAL[table](c));
		if (rowId) updates.push({ ROWID: rowId, ...c });
		else inserts.push(c);
	}
	const t = app.datastore().table(table);
	for (let i = 0; i < inserts.length; i += 100) await t.insertRows(inserts.slice(i, i + 100));
	for (let i = 0; i < updates.length; i += 100) await t.updateRows(updates.slice(i, i + 100));
	return sendJson(res, 200, {
		table, read: page.rows.length, inserted: inserts.length, updated: updates.length, orphans, next: page.next
	});
}

async function pullObjects(app, body, sendJson, res) {
	const map = bucketMap();
	const from = String(body.bucket || '');
	const to = map[from];
	if (!to) return sendJson(res, 400, { error: 'Unknown bucket.' });
	// Named files only (at most 2): how the latest Android install is copied
	// across, the one thing the page-by-page copy leaves behind.
	if (Array.isArray(body.only) && body.only.length) {
		const copied = [];
		for (const key of body.only.slice(0, 2).map(String)) {
			if (!/^releases\/android\/BluJem-[0-9.]+\.apk$/.test(key)) continue;
			const bytes = await fromSource('migrate/object', { bucket: from, key });
			await app.stratus().bucket(to).putObject(key, Readable.from([bytes]), {
				overwrite: true, contentType: 'application/vnd.android.package-archive'
			});
			copied.push({ key, bytes: bytes.length });
		}
		return sendJson(res, 200, { bucket: to, copied });
	}
	const max = Math.min(OBJECT_PAGE, Math.max(1, Number(body.max) || OBJECT_PAGE));
	const page = await fromSource('migrate/objects', { bucket: from, token: body.token || null, max });
	const profileIds = page.objects
		.map((o) => /^profiles\/(\d+)\.json$/.exec(o.key)).filter(Boolean).map((m) => m[1]);
	const ids = await newIds(app, profileIds);
	const target = app.stratus().bucket(to);
	const copied = [];
	let skipped = 0;
	for (const o of page.objects) {
		if (!o.key || o.key.endsWith('/')) continue;
		// Old Android installs (70 MB each): 1.40.0 is published to this
		// project afresh, so they stay behind.
		if (/\.apk$/i.test(o.key)) { skipped++; continue; }
		const bytes = await fromSource('migrate/object', { bucket: from, key: o.key });
		const key = renamedKey(o.key, (old) => ids.get(old));
		await target.putObject(key, Readable.from([bytes]), {
			overwrite: true, contentType: o.type || 'application/octet-stream'
		});
		copied.push({ key, bytes: bytes.length, renamed: key !== o.key });
	}
	return sendJson(res, 200, { bucket: to, copied: copied.length, skipped, renamed: copied.filter((c) => c.renamed).length, bytes: copied.reduce((n, c) => n + c.bytes, 0), next: page.next });
}

/** The migrate/* routes. Answers 404 to anyone without the key. */
async function migrate(app, req, route, body, sendJson, res) {
	if (!keyOk(req)) return sendJson(res, 404, { error: `Unknown route: ${route}` });
	if (isTarget()) {
		if (route === 'migrate/pull-rows') return pullRows(app, body, sendJson, res);
		if (route === 'migrate/pull-objects') return pullObjects(app, body, sendJson, res);
	} else {
		if (route === 'migrate/rows') return sourceRows(app, body, sendJson, res);
		if (route === 'migrate/objects') return sourceObjects(app, body, sendJson, res);
		if (route === 'migrate/object') return sourceObject(app, body, sendJson, res);
	}
	return sendJson(res, 404, { error: `Unknown route: ${route}` });
}

module.exports = { migrate, idsIn, copyOf, renamedKey, createdMillis, NATURAL, TABLES };
