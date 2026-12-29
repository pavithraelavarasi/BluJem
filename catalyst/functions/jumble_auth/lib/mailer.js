'use strict';

/**
 * Sends the password-reset email. Two ways, tried in this order:
 *
 *  1. SMTP, when SMTP_HOST, SMTP_USER and SMTP_PASS are set: a normal mailbox
 *     (for example Zoho Mail, smtp.zoho.in) with an app password. Catalyst Mail
 *     now wants the sender's whole domain verified, which a Gmail or other
 *     public address can never pass.
 *  2. Catalyst Mail, otherwise (needs a sender on a verified domain).
 *
 * Settings (secret, in catalyst-config.json / the console):
 *  - SMTP_HOST (default none), SMTP_PORT (default 465), SMTP_USER, SMTP_PASS
 *  - SMTP_FROM: the address shown as sender (default SMTP_USER)
 *  - SMTP_FROM_NAME: the name shown (default "BluJem")
 */

const nodemailer = require('nodemailer');

const TIMEOUT_MS = 10000;

/** Whether the SMTP settings are all there. */
const smtpConfigured = (env = process.env) =>
	Boolean(String(env.SMTP_HOST || '').trim() && String(env.SMTP_USER || '').trim() && String(env.SMTP_PASS || '').trim());

/** The "BluJem <address>" the email says it is from. */
function fromHeader(env = process.env) {
	const address = String(env.SMTP_FROM || env.SMTP_USER || '').trim();
	const name = String(env.SMTP_FROM_NAME || 'BluJem').replace(/["<>\r\n]/g, '').trim();
	return name ? `"${name}" <${address}>` : address;
}

function transport(env, create = nodemailer.createTransport) {
	const port = Number(env.SMTP_PORT) || 465;
	return create({
		host: String(env.SMTP_HOST).trim(),
		port,
		secure: port === 465,
		auth: { user: String(env.SMTP_USER).trim(), pass: String(env.SMTP_PASS) },
		connectionTimeout: TIMEOUT_MS,
		greetingTimeout: TIMEOUT_MS,
		socketTimeout: TIMEOUT_MS
	});
}

/**
 * Sends { to, subject, html }. [catalystSend] is the Catalyst Mail fallback:
 * it is given the same message and returns a promise. Rejects when sending
 * fails, so the caller can tell the player to try again.
 */
async function sendMail(message, { env = process.env, create, catalystSend } = {}) {
	if (smtpConfigured(env)) {
		await transport(env, create).sendMail({
			from: fromHeader(env), to: message.to, subject: message.subject, html: message.html
		});
		return 'smtp';
	}
	await catalystSend(message);
	return 'catalyst';
}

module.exports = { sendMail, smtpConfigured, fromHeader };
