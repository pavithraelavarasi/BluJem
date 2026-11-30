'use strict';

/**
 * When each puzzle goes live, in India's time (IST, UTC+5:30, no daylight
 * saving). Every day, Sunday included, has three 4-word puzzles: morning at
 * 9:00, afternoon at 15:00 and night at 21:00. The morning puzzle opens the
 * moment the admin publishes it — but not before 9:00, so one uploaded ahead
 * waits for its time.
 *
 * Sundays used to have one 6-word Mega Jumble instead (slot "sunday", from
 * 6:00). No new ones are taken, but the slot stays so those already stored
 * still open and show as before.
 * The afternoon and night ones open at their time sharp. The afternoon slot
 * keeps its old name, evening, from when it was the second of two at 16:00.
 * The app's twin is lib/core/slots.dart.
 */

const SLOTS = {
	morning: { hour: 9, words: 4, label: 'Morning', onPublish: true },
	evening: { hour: 15, words: 4, label: 'Afternoon', onPublish: false },
	night: { hour: 21, words: 4, label: 'Night', onPublish: false },
	sunday: { hour: 6, words: 6, label: 'Mega Jumble', onPublish: true }
};

const IST_OFFSET_MS = 5.5 * 3600 * 1000;

function isIsoDate(value) {
	if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
	const [y, m, d] = value.split('-').map(Number);
	const date = new Date(Date.UTC(y, m - 1, d));
	return date.getUTCFullYear() === y && date.getUTCMonth() === m - 1 && date.getUTCDate() === d;
}

function isSunday(isoDate) {
	const [y, m, d] = String(isoDate).split('-').map(Number);
	return new Date(Date.UTC(y, m - 1, d)).getUTCDay() === 0;
}

/** The slots a day takes uploads for: three, every day of the week. */
function slotsFor() {
	return ['morning', 'evening', 'night'];
}

/**
 * What a puzzle stored without a slot counts as: its day's first slot back
 * then — the Mega Jumble on a Sunday — so those old rows keep their times.
 */
function defaultSlot(isoDate) {
	return isSunday(isoDate) ? 'sunday' : 'morning';
}

/** Why [slot] cannot be on [isoDate], or null when it can. */
function slotProblem(isoDate, slot) {
	if (!isIsoDate(isoDate)) return 'The date must be a real date, written yyyy-MM-dd.';
	if (slot === 'sunday') return 'There is no Sunday Mega BluJem any more: use morning, evening or night, on Sundays too.';
	if (!slotsFor(isoDate).includes(slot)) return 'The slot must be morning, evening or night.';
	return null;
}

/** The earliest [slot] on [isoDate] can go live — its fixed time for the afternoon and night — in epoch ms. */
function publishAt(isoDate, slot) {
	const [y, m, d] = isoDate.split('-').map(Number);
	return Date.UTC(y, m - 1, d, SLOTS[slot].hour) - IST_OFFSET_MS;
}

/**
 * When a puzzle being published now goes live. An afternoon or night puzzle
 * keeps its fixed time. A morning or Sunday one opens now, or at its time if
 * that is later; [previous] is the row as it was, so republishing one that
 * is already out (to fix a typo) keeps the time it first went out.
 */
function openingTime(isoDate, slot, now = Date.now(), previous = null) {
	const earliest = publishAt(isoDate, slot);
	if (!SLOTS[slot].onPublish) return earliest;
	const wasOut = previous
		&& String(previous.Published) === 'true'
		&& previous.PublishDate === isoDate
		&& (previous.Slot || defaultSlot(isoDate)) === slot
		&& isReleased(previous, now);
	if (wasOut) return releaseTime(previous);
	if (now <= earliest) return earliest;
	// Off the whole minute, so a puzzle that went out on publishing (and was
	// announced then) never looks like one waiting for the timer.
	return now % 60000 === 0 ? now + 1 : now;
}

/** Whether [ms] is a timed opening (9:00, 15:00, …) rather than a publish moment. */
function isTimedOpening(ms) {
	return Number.isFinite(ms) && ms % 60000 === 0;
}

/** India's date at [now] (epoch ms), yyyy-MM-dd. */
function indiaDate(now = Date.now()) {
	return new Date(now + IST_OFFSET_MS).toISOString().slice(0, 10);
}

/** When a stored puzzle goes live: its PublishAt, or for an older row its date's first slot. */
function releaseTime(row) {
	const stored = Number(row.PublishAt || 0);
	if (stored > 0) return stored;
	const date = String(row.PublishDate || '');
	if (!isIsoDate(date)) return Infinity;
	return publishAt(date, SLOTS[row.Slot] ? row.Slot : defaultSlot(date));
}

function isReleased(row, now = Date.now()) {
	return releaseTime(row) <= now;
}

/**
 * Puzzles open at the phone's own 9:00, 15:00 and 21:00 (the app decides,
 * lib/core/slots.dart), so a player in New York gets the 28th's night puzzle
 * at 21:00 on the 28th there. The server hands a puzzle out once it is open
 * somewhere: its slot's time in the first time zone to reach it (UTC+14), or
 * the moment the admin published a morning one, if that is later. The app
 * downloads it then and keeps it locked until its own time.
 */
const EARLIEST_ZONE_MS = 14 * 3600 * 1000;

function openSomewhereAt(row) {
	const date = String(row.PublishDate || '');
	if (!isIsoDate(date)) return releaseTime(row);
	const slot = SLOTS[row.Slot] ? row.Slot : defaultSlot(date);
	const [y, m, d] = date.split('-').map(Number);
	const first = Date.UTC(y, m - 1, d, SLOTS[slot].hour) - EARLIEST_ZONE_MS;
	const stored = Number(row.PublishAt || 0);
	// Off the whole minute: a morning one opened when it was published.
	if (SLOTS[slot].onPublish && stored > 0 && !isTimedOpening(stored)) return Math.max(first, stored);
	return first;
}

function isOutSomewhere(row, now = Date.now()) {
	return openSomewhereAt(row) <= now;
}

/**
 * The player's date at [now], from the phone's offset from UTC in minutes
 * (+330 in India, -300 in New York). Older apps send none: India's.
 */
function playerDate(now = Date.now(), offsetMinutes) {
	const n = Number(offsetMinutes);
	const offset = Number.isFinite(n) ? Math.max(-12 * 60, Math.min(14 * 60, Math.round(n))) : 330;
	return new Date(now + offset * 60000).toISOString().slice(0, 10);
}

module.exports = { SLOTS, isIsoDate, isSunday, slotsFor, defaultSlot, slotProblem, publishAt, openingTime, isTimedOpening, indiaDate, releaseTime, isReleased, openSomewhereAt, isOutSomewhere, playerDate };
