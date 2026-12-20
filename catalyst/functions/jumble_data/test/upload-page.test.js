'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { uploadPage } = require('../lib/upload-page');

const script = () => uploadPage('https://example.test/server/jumble_data/execute/').match(/<script>([\s\S]*)<\/script>/)[1];

test('the admin page script is valid JavaScript', () => {
	assert.doesNotThrow(() => new Function(script()));
});

test('editing keeps date and slot open and says which puzzle is edited', () => {
	const js = script();
	assert.match(js, /editingId: editing\.id/);
	assert.doesNotMatch(js, /\$\('date'\)\.disabled = true/);
	assert.doesNotMatch(js, /\$\('slot'\)\.disabled = true/);
});

test('an upload into a taken slot asks before replacing', () => {
	const js = script();
	assert.match(js, /reply\.conflict/);
	assert.match(js, /body\.replace = true/);
});
