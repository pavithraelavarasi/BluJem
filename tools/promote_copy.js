#!/usr/bin/env node
'use strict';

/**
 * Copies Development into Production (inside the Jambav org), server to server:
 * Production's jumble_data pulls pages from Development's and saves them,
 * keeping every player's earlier ids. Safe to run again: rows are matched by
 * their natural keys and updated, files overwritten (see
 * catalyst/functions/jumble_data/lib/migrate.js, MIGRATE_PROMOTE).
 *
 *   node tools/promote_copy.js                    all tables, then the files
 *   node tools/promote_copy.js --tables UserScores    only these tables
 *   node tools/promote_copy.js --no-files         skip the pictures
 *   node tools/promote_copy.js --files-only       only the pictures
 *
 * The key (MIGRATE_KEY) is read from catalyst/functions/jumble_data/
 * catalyst-config.json and never printed. Only counts are printed. Needs
 * MIGRATE_FROM and MIGRATE_PROMOTE set on Production's jumble_data.
 */

const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.resolve(__dirname, '..');
const BASE = process.env.PROD_BASE || 'https://blujem-60058535742.catalystserverless.in/server/jumble_data/execute/migrate';
const TABLES = ['Users', 'Puzzles', 'PuzzleCompletions', 'PuzzleScores', 'UserScores'];
const BUCKETS = ['blujem-jambav', 'blujem-jambav-sources'];

const args = process.argv.slice(2);
const flag = (f) => args.includes(f);
const value = (f) => { const i = args.indexOf(f); return i >= 0 ? args[i + 1] : null; };

const cfg = JSON.parse(fs.readFileSync(path.join(ROOT, 'catalyst/functions/jumble_data/catalyst-config.json'), 'utf8'));
const KEY = cfg.deployment.env_variables.MIGRATE_KEY;
if (!KEY || KEY.length < 32) { console.error('MIGRATE_KEY missing in jumble_data/catalyst-config.json'); process.exit(2); }

async function call(route, body, tries = 3) {
	for (let attempt = 1; ; attempt++) {
		try {
			const res = await fetch(`${BASE}/${route}`, {
				method: 'POST',
				headers: { 'Content-Type': 'application/json', 'X-Migrate-Key': KEY },
				body: JSON.stringify(body),
				signal: AbortSignal.timeout(280000)
			});
			const text = await res.text();
			if (!res.ok) throw new Error(`${route} answered ${res.status}: ${text.slice(0, 160)}`);
			return JSON.parse(text);
		} catch (e) {
			if (attempt >= tries) throw e;
			console.log(`  retry ${attempt} (${String(e.message).slice(0, 80)})`);
			await new Promise((r) => setTimeout(r, 3000 * attempt));
		}
	}
}

async function copyTable(table) {
	const total = { read: 0, inserted: 0, updated: 0, orphans: 0 };
	for (let start = 0; start !== null && start !== undefined;) {
		const r = await call('pull-rows', { table, start });
		for (const k of Object.keys(total)) total[k] += Number(r[k]) || 0;
		start = r.next;
		process.stdout.write(`  ${table}: ${total.read} read\r`);
	}
	console.log(`  ${table}: read ${total.read}, new ${total.inserted}, updated ${total.updated}, without a player ${total.orphans}`);
	return total;
}

async function copyFiles(bucket) {
	const total = { copied: 0, skipped: 0, renamed: 0, bytes: 0 };
	for (let token = null, first = true; first || token; first = false) {
		const r = await call('pull-objects', { bucket, token });
		total.copied += r.copied || 0; total.skipped += r.skipped || 0;
		total.renamed += r.renamed || 0; total.bytes += r.bytes || 0;
		token = r.next || null;
		process.stdout.write(`  ${bucket}: ${total.copied} files\r`);
	}
	console.log(`  ${bucket}: ${total.copied} files copied (${(total.bytes / 1048576).toFixed(0)} MB), ${total.skipped} skipped, ${total.renamed} profile files renamed`);
}

(async () => {
	const started = Date.now();
	if (!flag('--files-only')) {
		const only = value('--tables');
		const list = only ? only.split(',') : TABLES;
		// Scores and completions are matched to players already in Production.
		// Copied without their players, they would be saved under Development's
		// ids, which belong to nobody (or somebody else) in Production.
		if (list.some((t) => t !== 'Users' && t !== 'Puzzles') && !list.includes('Users') && !flag('--force')) {
			console.error('Copy Users in the same run (or add --force if Users are already up to date).');
			process.exit(2);
		}
		for (const t of list) {
			if (!TABLES.includes(t)) { console.error(`Unknown table ${t}`); process.exit(2); }
			console.log(`Table ${t}`);
			await copyTable(t);
		}
	}
	if (!flag('--no-files') && !value('--tables')) {
		for (const b of BUCKETS) { console.log(`Files ${b}`); await copyFiles(b); }
	}
	console.log(`Done in ${Math.round((Date.now() - started) / 1000)} s.`);
})().catch((e) => { console.error(`Stopped: ${String(e.message).slice(0, 300)}`); process.exit(1); });
