'use strict';

/**
 * "Asha cracked it!" as a Cliq card (puzzle, time, result, points), sent by a
 * Cliq bot to the people named in CLIQ_USER for every solve.
 *
 * Two settings, both unset in Development so testing stays quiet:
 *  - CLIQ_BOT_URL: the bot's message address from Cliq, key included, so it
 *    is a secret (https://cliq.zoho.in/api/v2/bots/<bot>/message?zapikey=...)
 *  - CLIQ_USER: who receives it: Cliq email addresses, comma separated
 * A slow or failing Cliq never touches the player: the call is capped at a
 * few seconds and its errors are swallowed.
 */

const TIMEOUT_MS = 2500;

/** 134 seconds as "2:14". */
function clock(seconds) {
	const s = Math.max(0, Math.round(Number(seconds) || 0));
	return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

const SLOT_ICONS = { morning: '🌅', evening: '☀️', night: '🌙', sunday: '🎉' };
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/** "2026-12-19" as "19 Dec 2026"; anything else as it came. */
function prettyDate(iso) {
	const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(String(iso || ''));
	return m ? `${Number(m[3])} ${MONTHS[Number(m[2]) - 1]} ${m[1]}` : String(iso || '');
}

/**
 * The message: plain text for notifications and phones that cannot draw the
 * card, and a card with the puzzle, time, result and points.
 */
function solvePayload({ name, seconds, perfect, points, date, slot, slotLabel, practice = false }) {
	const who = String(name || '').trim() || 'A player';
	const icon = SLOT_ICONS[slot] || '🧩';
	const puzzle = slotLabel ? `${slotLabel} puzzle` : 'Puzzle';
	const result = perfect ? '⭐ Perfect' : practice ? 'Solved in practice mode' : 'Solved';
	const day = prettyDate(date);
	const time = practice ? 'Time was up' : clock(seconds);
	const data = [{ '⏱ Time': time }, { 'Result': result }];
	if (Number.isFinite(Number(points))) data.push({ '🏆 Points': String(Math.round(Number(points))) });
	if (day) data.push({ '📅 Sheet': day });
	return {
		text: `${who} cracked it! ${puzzle}, ${practice ? 'solved in practice mode after the time was up' : clock(seconds)}${perfect ? ', perfect' : ''}`,
		card: { title: `${icon} BluJem · ${puzzle}`, theme: 'modern-inline' },
		slides: [{ type: 'text', data: `*${who}* cracked it!` }, { type: 'label', data }]
	};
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
			body: JSON.stringify({ ...solvePayload(info), userids: String(env.CLIQ_USER).trim() }),
			signal: AbortSignal.timeout(TIMEOUT_MS)
		});
		return res.ok;
	} catch (error) {
		return false;
	}
}

module.exports = { clock, prettyDate, solvePayload, configured, notifySolve };
