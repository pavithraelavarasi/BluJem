'use strict';

/**
 * The team's Cliq channel as an inbox. A Cliq bot (BluJemChat) is added to the
 * channel; when someone @mentions it, its Deluge handler posts the message
 * here, and it is kept in the Requests table for triage (todo / bug / feature).
 *
 * This only ever WRITES a row. Nothing here changes the game, the puzzles or a
 * player, and chat text is never run or trusted: it is stored as plain text for
 * a person (or Claude, under that person's say-so) to read.
 *
 * Two settings, both secret, in catalyst-config.json:
 *  - CLIQ_INBOX_KEY:   sent by the bot as header x-blujem-key
 *  - CLIQ_INBOX_ALLOW: Cliq email addresses allowed to log requests, comma
 *                      separated. Anyone else is ignored. Unset, nobody is.
 */

const MAX_TEXT = 2000;
const KINDS = ['bug', 'todo', 'feature'];

/** The text without the bot's own @mention, trimmed and capped. */
function cleanText(raw, botName = 'BluJemChat') {
	const mention = new RegExp(`\\{@[^}]*\\}|@${botName}\\b`, 'gi');
	return String(raw || '').replace(mention, ' ').replace(/\s+/g, ' ').trim().slice(0, MAX_TEXT);
}

/** "bug: the pill overlaps" -> { kind: 'bug', text: 'the pill overlaps' }; no prefix -> kind ''. */
function splitKind(text) {
	const m = /^(bug|todo|feature)\s*[:\-]\s*(.+)$/i.exec(text);
	return m ? { kind: m[1].toLowerCase(), text: m[2].trim() } : { kind: '', text };
}

/** The allowed senders as a Set of lower-case emails. */
function allowed(env = process.env) {
	return new Set(String(env.CLIQ_INBOX_ALLOW || '').split(',').map((s) => s.trim().toLowerCase()).filter(Boolean));
}

/**
 * What to do with one message from the bot. Pure: returns either
 * { ignore: reply } or { row } to be saved.
 */
function interpret(body, env = process.env) {
	const sender = String(body?.sender || body?.email || '').trim().toLowerCase();
	if (!sender || !allowed(env).has(sender)) {
		return { ignore: 'Only the BluJem team can add requests here.' };
	}
	const { kind, text } = splitKind(cleanText(body.text, env.CLIQ_BOT_NAME || 'BluJemChat'));
	if (!text) return { ignore: 'Tell me what to add, e.g. "@BluJemChat bug: the hint pill overlaps".' };
	return {
		row: {
			Sender: sender,
			SenderName: String(body.name || '').trim().slice(0, 80),
			Text: text,
			Kind: kind,
			Status: 'new',
			MessageId: String(body.messageId || '').trim().slice(0, 80)
		}
	};
}

/** The bot's reply once a request is saved. */
function receipt(row, id) {
	const label = KINDS.includes(row.Kind) ? row.Kind : 'request';
	return `Got it, logged as ${label} #${id}. ✅`;
}

module.exports = { cleanText, splitKind, allowed, interpret, receipt, KINDS, MAX_TEXT };
