#!/usr/bin/env node
'use strict';

/**
 * Reads the team's Cliq channel silently and files the allowed people's
 * messages in requests/inbox.jsonl (one JSON object per line). Posts nothing.
 * See lib/cliq-inbox.js and docs/cliq-inbox-setup.md.
 *
 *   node tools/cliq_inbox.js            read and file
 *   node tools/cliq_inbox.js --notify   the same, and show a macOS notification
 *                                       when something new was filed
 *
 * Settings come from tools/.env.cliq (KEY=VALUE lines, gitignored) and the
 * environment. Safe to run as often as you like: what is already filed is
 * skipped.
 */

const fs = require('node:fs');
const path = require('node:path');
const { execFile } = require('node:child_process');
const inbox = require('./lib/cliq-inbox');

const ROOT = path.resolve(__dirname, '..');
const ENV_FILE = path.join(__dirname, '.env.cliq');
const DIR = path.join(ROOT, 'requests');
const FILE = path.join(DIR, 'inbox.jsonl');
const CURSOR = path.join(DIR, 'cursor.json');

/** The newest Cliq message time already looked at (kept or not). */
function readCursor() {
	try { return Number(JSON.parse(fs.readFileSync(CURSOR, 'utf8')).seenUntil) || 0; } catch (e) { return 0; }
}

function loadEnvFile(file) {
	const env = {};
	if (!fs.existsSync(file)) return env;
	for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
		const m = /^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/.exec(line);
		if (m && !line.trim().startsWith('#')) env[m[1]] = m[2].replace(/^(['"])(.*)\1$/, '$2');
	}
	return env;
}

/** Everything already filed: its message ids and the newest message time. */
function filed() {
	const ids = new Set();
	let newest = 0;
	if (fs.existsSync(FILE)) {
		for (const line of fs.readFileSync(FILE, 'utf8').split('\n')) {
			if (!line.trim()) continue;
			try {
				const row = JSON.parse(line);
				if (row.MessageId) ids.add(row.MessageId);
				newest = Math.max(newest, Number(row.SentAt) || 0);
			} catch (e) { /* skip a damaged line */ }
		}
	}
	return { ids, newest };
}

async function main() {
	const env = { ...loadEnvFile(ENV_FILE), ...process.env };
	if (!inbox.configured(env)) {
		console.error('Cliq reading is not set up: fill tools/.env.cliq (see docs/cliq-inbox-setup.md).');
		process.exit(2);
	}
	const { ids, newest } = filed();
	const messages = await inbox.fetchMessages(env, fetch, inbox.startFrom(Math.max(newest, readCursor()), env));
	const { rows, seen } = inbox.interpret(messages, { allow: inbox.allowed(env), known: ids });
	if (rows.length) {
		fs.mkdirSync(DIR, { recursive: true });
		fs.appendFileSync(FILE, rows.map((r) => JSON.stringify({ ...r, FiledAt: Date.now() })).join('\n') + '\n');
	}
	const latest = messages.reduce((n, m) => Math.max(n, Number(m.time) || 0), 0);
	if (latest) {
		fs.mkdirSync(DIR, { recursive: true });
		fs.writeFileSync(CURSOR, JSON.stringify({ seenUntil: Math.max(latest, readCursor()) }));
	}
	if (rows.length && process.argv.includes('--notify')) {
		const n = rows.length;
		execFile('osascript', ['-e', `display notification "${n} new message${n === 1 ? '' : 's'} in JP - BluJem. Say: check cliq" with title "BluJem Cliq"`], () => {});
	}
	console.log(`Filed ${rows.length} new message${rows.length === 1 ? '' : 's'} in requests/inbox.jsonl.`);
	if (!inbox.allowed(env).size && seen.length) {
		console.log('CLIQ_INBOX_ALLOW is empty, so nothing is kept. People seen in the channel (id, name):');
		for (const s of seen) console.log(`  ${s.id}  ${s.name}`);
	}
}

main().catch((e) => { console.error(`Could not read Cliq: ${String(e.message || e).slice(0, 200)}`); process.exit(1); });
