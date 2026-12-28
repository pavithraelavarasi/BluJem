'use strict';

/**
 * The team's Cliq channel as a silent inbox, read on this Mac by
 * tools/cliq_inbox.js. It asks Cliq for what was posted in the channel since
 * the last look, and the messages of the people on the allowlist are appended
 * to requests/inbox.jsonl for triage (todo / bug / feature). Nothing is ever
 * posted back to the channel.
 *
 * It only READS Cliq and WRITES local files. Chat text is never run or
 * trusted: it is stored as plain text for a person (or Claude, under that
 * person's say-so) to read.
 *
 * Settings, in the gitignored tools/.env.cliq (or the environment):
 *  - CLIQ_READ_CLIENT_ID / CLIQ_READ_CLIENT_SECRET / CLIQ_READ_REFRESH_TOKEN:
 *      a Zoho Self Client with ZohoCliq.Messages.READ and ZohoCliq.Channels.READ
 *  - CLIQ_CHANNEL_NAME: the channel, e.g. "JP - BluJem"
 *  - CLIQ_INBOX_ALLOW: Cliq user ids allowed to log requests, comma separated.
 *      "*" keeps everyone who posts. Unset, nothing is kept (the run just
 *      lists who it saw, to pick from).
 * Optional: CLIQ_API (default https://cliq.zoho.in), CLIQ_ACCOUNTS
 *  (default https://accounts.zoho.in), CLIQ_INBOX_START_HOURS (first look-back, 24).
 */

const MAX_TEXT = 2000;
const KINDS = ['bug', 'todo', 'feature'];
const TIMEOUT_MS = 8000;

/** The text tidied and capped. */
function cleanText(raw) {
	return String(raw || '').replace(/\s+/g, ' ').trim().slice(0, MAX_TEXT);
}

/** "bug: the pill overlaps" -> { kind: 'bug', text: 'the pill overlaps' }; no prefix -> kind ''. */
function splitKind(text) {
	const m = /^(bug|todo|feature)\s*[:\-]\s*(.+)$/i.exec(text);
	return m ? { kind: m[1].toLowerCase(), text: m[2].trim() } : { kind: '', text };
}

/** The allowed sender ids as a Set. "*" means everyone who posts in the channel. */
function allowed(env = process.env) {
	return new Set(String(env.CLIQ_INBOX_ALLOW || '').split(',').map((s) => s.trim()).filter(Boolean));
}

const everyone = (allow) => allow.has('*');

/** Whether the Cliq reading settings are all there. */
function configured(env = process.env) {
	return ['CLIQ_READ_CLIENT_ID', 'CLIQ_READ_CLIENT_SECRET', 'CLIQ_READ_REFRESH_TOKEN', 'CLIQ_CHANNEL_NAME']
		.every((k) => String(env[k] || '').trim());
}

const api = (env) => String(env.CLIQ_API || 'https://cliq.zoho.in').replace(/\/+$/, '');
const accounts = (env) => String(env.CLIQ_ACCOUNTS || 'https://accounts.zoho.in').replace(/\/+$/, '');

async function getJson(fetchImpl, url, init = {}) {
	const res = await fetchImpl(url, { ...init, signal: AbortSignal.timeout(TIMEOUT_MS) });
	const text = await res.text();
	let json = null;
	try { json = text ? JSON.parse(text) : null; } catch (e) { /* not JSON */ }
	if (!res.ok) throw new Error(`Cliq answered ${res.status}`);
	return json;
}

/** A fresh one-hour access token from the refresh token. */
async function accessToken(env, fetchImpl) {
	const body = new URLSearchParams({
		grant_type: 'refresh_token',
		client_id: String(env.CLIQ_READ_CLIENT_ID).trim(),
		client_secret: String(env.CLIQ_READ_CLIENT_SECRET).trim(),
		refresh_token: String(env.CLIQ_READ_REFRESH_TOKEN).trim()
	});
	const json = await getJson(fetchImpl, `${accounts(env)}/oauth/v2/token`, { method: 'POST', body });
	if (!json?.access_token) throw new Error('Zoho gave no access token');
	return json.access_token;
}

let chatIdCache = { name: '', id: '' };

/** The message stream (chat_id) of the channel named in settings. */
async function channelChatId(env, fetchImpl, token) {
	const name = String(env.CLIQ_CHANNEL_NAME).trim();
	if (chatIdCache.name === name && chatIdCache.id) return chatIdCache.id;
	const json = await getJson(fetchImpl, `${api(env)}/api/v2/channels?name=${encodeURIComponent(name)}`,
		{ headers: { Authorization: `Zoho-oauthtoken ${token}` } });
	// Cliq names channels with a leading #: "#JP - BluJem".
	const plain = (v) => String(v || '').trim().replace(/^#/, '').toLowerCase();
	const want = plain(name);
	const found = (json?.channels || []).find((c) => plain(c.name) === want || plain(c.unique_name) === want);
	if (!found?.chat_id) throw new Error(`Channel "${name}" not found`);
	chatIdCache = { name, id: found.chat_id };
	return found.chat_id;
}

/** The text of a Cliq message, or '' for anything that is not text. */
function messageText(m) {
	if (String(m?.type || 'text') !== 'text') return '';
	const c = m.content;
	return cleanText(typeof c === 'string' ? c : c?.text);
}

/**
 * What to do with a batch of Cliq messages. Pure: { rows, seen } where rows
 * are the new, allowed, textual messages (oldest first, none already in
 * [known]) and seen lists the other senders by id and name, for picking an
 * allowlist from.
 */
function interpret(messages, { allow, known = new Set() }) {
	const rows = [];
	const seen = new Map();
	const ordered = [...(messages || [])].sort((a, b) => Number(a.time) - Number(b.time));
	for (const m of ordered) {
		const id = String(m?.sender?.id ?? m?.sender?.senderID ?? '');
		const name = String(m?.sender?.name ?? m?.sender?.senderName ?? '');
		if (!id) continue;
		if (!everyone(allow) && !allow.has(id)) { seen.set(id, name); continue; }
		const mid = String(m.id || '');
		if (mid && known.has(mid)) continue;
		const { kind, text } = splitKind(messageText(m));
		if (!text) continue;
		rows.push({
			Sender: id, SenderName: name.slice(0, 80), Text: text, Kind: kind, Status: 'new',
			MessageId: mid.slice(0, 80), SentAt: Number(m.time) || 0
		});
	}
	return { rows, seen: [...seen].map(([id, name]) => ({ id, name })) };
}

/** Up to 100 messages of the channel posted after [fromMs]. */
async function fetchMessages(env, fetchImpl, fromMs) {
	const token = await accessToken(env, fetchImpl);
	const chat = await channelChatId(env, fetchImpl, token);
	const json = await getJson(fetchImpl, `${api(env)}/api/v2/chats/${encodeURIComponent(chat)}/messages?fromtime=${fromMs}&limit=100`,
		{ headers: { Authorization: `Zoho-oauthtoken ${token}` } });
	return json?.data || [];
}

/** Where to start looking: just after the newest kept message, else a day back. */
function startFrom(newestMs, env = process.env, now = Date.now()) {
	const hours = Number(env.CLIQ_INBOX_START_HOURS) > 0 ? Number(env.CLIQ_INBOX_START_HOURS) : 24;
	return newestMs > 0 ? newestMs + 1 : now - hours * 3600 * 1000;
}

module.exports = {
	cleanText, splitKind, allowed, configured, messageText, interpret, fetchMessages, startFrom, accessToken, KINDS, MAX_TEXT
};
