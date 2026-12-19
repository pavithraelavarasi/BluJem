'use strict';

/**
 * "Asha cracked it in 2:14": one Zoho Cliq message to one person for every
 * solve, sent by a Cliq bot.
 *
 * Two settings, both unset in Development so testing stays quiet:
 *  - CLIQ_BOT_URL: the bot's message address from Cliq, key included, so it
 *    is a secret (https://cliq.zoho.in/api/v2/bots/<bot>/message?zapikey=...)
 *  - CLIQ_USER: whose Cliq account receives it (an email address)
 * A slow or failing Cliq never touches the player: the call is capped at a
 * few seconds and its errors are swallowed.
 */

const TIMEOUT_MS = 2500;

/** 134 seconds as "2:14". */
function clock(seconds) {
	const s = Math.max(0, Math.round(Number(seconds) || 0));
	return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

/** The text of the message; [perfect] adds a star. */
function solveMessage({ name, seconds, perfect, date }) {
	const who = String(name || '').trim() || 'A player';
	const day = date ? ` (${date})` : '';
	return `${who} cracked the puzzle${day} in ${clock(seconds)}${perfect ? ' ★ perfect' : ''}`;
}

/** Whether the two settings are there. */
const configured = (env = process.env) => Boolean(String(env.CLIQ_BOT_URL || '').trim() && String(env.CLIQ_USER || '').trim());

/** Sends it. Resolves true when Cliq accepted it; never throws. */
async function notifySolve(info, { env = process.env, fetchImpl = fetch } = {}) {
	if (!configured(env)) return false;
	try {
		const res = await fetchImpl(String(env.CLIQ_BOT_URL).trim(), {
			method: 'POST',
			headers: { 'Content-Type': 'application/json' },
			body: JSON.stringify({ text: solveMessage(info), userids: String(env.CLIQ_USER).trim() }),
			signal: AbortSignal.timeout(TIMEOUT_MS)
		});
		return res.ok;
	} catch (error) {
		return false;
	}
}

module.exports = { clock, solveMessage, configured, notifySolve };
