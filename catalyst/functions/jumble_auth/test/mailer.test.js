'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { sendMail, smtpConfigured, fromHeader } = require('../lib/mailer');

const smtpEnv = { SMTP_HOST: 'smtp.zoho.in', SMTP_USER: 'bot@example.com', SMTP_PASS: 'app-pass' };
const message = { to: 'p@example.com', subject: 'Your BluJem code: 123456', html: '<p>hi</p>' };

test('SMTP is used only when host, user and password are all set', () => {
	assert.equal(smtpConfigured(smtpEnv), true);
	assert.equal(smtpConfigured({ ...smtpEnv, SMTP_PASS: '' }), false);
	assert.equal(smtpConfigured({}), false);
});

test('the sender shows a display name and defaults to the login', () => {
	assert.equal(fromHeader(smtpEnv), '"BluJem" <bot@example.com>');
	assert.equal(fromHeader({ ...smtpEnv, SMTP_FROM: 'noreply@example.com', SMTP_FROM_NAME: 'Blu"Jem<x>' }), '"BluJemx" <noreply@example.com>');
});

test('with SMTP set, the email goes through SMTP on port 465 (secure) and not Catalyst Mail', async () => {
	const sent = [];
	let options;
	const create = (o) => { options = o; return { sendMail: async (m) => { sent.push(m); } }; };
	const used = await sendMail(message, { env: smtpEnv, create, catalystSend: async () => { throw new Error('should not be used'); } });
	assert.equal(used, 'smtp');
	assert.equal(options.host, 'smtp.zoho.in');
	assert.equal(options.secure, true);
	assert.equal(options.auth.user, 'bot@example.com');
	assert.deepEqual(sent[0], { from: '"BluJem" <bot@example.com>', to: 'p@example.com', subject: message.subject, html: message.html });
});

test('without SMTP settings it falls back to Catalyst Mail', async () => {
	const got = [];
	const used = await sendMail(message, { env: {}, catalystSend: async (m) => { got.push(m); } });
	assert.equal(used, 'catalyst');
	assert.deepEqual(got, [message]);
});

test('an SMTP failure is an error for the caller, never swallowed', async () => {
	const create = () => ({ sendMail: async () => { throw new Error('535 auth failed'); } });
	await assert.rejects(() => sendMail(message, { env: smtpEnv, create }), /535/);
});
