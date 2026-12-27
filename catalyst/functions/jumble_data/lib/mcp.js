'use strict';

/**
 * BluJem's MCP connector for ChatGPT (and any other MCP client): a small
 * JSON-RPC 2.0 server over plain HTTPS POST. It offers three tools to the
 * puzzle admin: upload a puzzle as a DRAFT, list upcoming puzzles, and read
 * one back. It cannot publish, delete or touch players: an admin still checks
 * a draft and presses Publish on the admin page.
 */

const PROTOCOLS = ['2025-06-18', '2025-03-26', '2024-11-05'];

const SLOT_ENUM = ['morning', 'evening', 'night'];

/** A picture ChatGPT attached: { download_url | download_link, file_id }, or a link. */
const FILE = {
	type: 'object',
	description: 'A picture file attached in the chat.',
	properties: { download_url: { type: 'string' }, file_id: { type: 'string' } },
	additionalProperties: true
};

const TOOLS = [
	{
		name: 'upload_puzzle',
		title: 'Upload a BluJem puzzle as a draft',
		description:
			'Saves one BluJem puzzle as a DRAFT for the admin to check and publish. It never publishes. ' +
			'Sending the same date and slot again replaces the earlier draft. A slot that already has a ' +
			'published puzzle is refused. Fix any problems it reports and send again.',
		inputSchema: {
			type: 'object',
			required: ['date', 'slot', 'text', 'words', 'final', 'cartoon'],
			properties: {
				date: { type: 'string', description: 'The puzzle day, yyyy-MM-dd (India time).' },
				slot: {
					type: 'string',
					enum: SLOT_ENUM,
					description: 'morning (9:00 AM), evening (the 3:00 PM afternoon puzzle) or night (9:00 PM). Every day has all three, Sunday included.'
				},
				text: {
					type: 'string',
					description:
						'One scrambled word per line, circled letters in CAPITALS and the rest in small letters; ' +
						'then an empty line; then the final answer boxes as \u25A1 with the punctuation as printed. ' +
						'Four words, at most 8 letters each. The number of \u25A1 must equal the number of capital letters.'
				},
				words: { type: 'array', items: { type: 'string' }, description: 'Each word unscrambled, same order as in text.' },
				final: { type: 'string', description: "The final answer's letters in the order of the boxes." },
				clue: { type: 'string', description: "The cartoon's caption, if it has one." },
				quip: { type: 'string', description: 'The short line shown with the puzzle, if any.' },
				cartoon: { ...FILE, description: 'The cartoon picture (only the cartoon, no letters or answer boxes).' },
				wordless: { ...FILE, description: 'The same cartoon with no speech bubbles or caption (the picture players share).' }
			}
		},
		annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
		_meta: { 'openai/fileParams': ['cartoon', 'wordless'] }
	},
	{
		name: 'list_puzzles',
		title: 'List BluJem puzzles by date',
		description: 'Lists the puzzles from a date on (default today), with their slot and whether each is a draft, published, or still missing answers. Use it to see which slots still need a puzzle.',
		inputSchema: {
			type: 'object',
			properties: {
				from: { type: 'string', description: 'First day, yyyy-MM-dd. Default: today (India).' },
				days: { type: 'integer', minimum: 1, maximum: 31, description: 'How many days to list. Default 7.' }
			}
		},
		annotations: { readOnlyHint: true, openWorldHint: false }
	},
	{
		name: 'get_puzzle',
		title: 'Read one BluJem puzzle',
		description: 'Returns one puzzle (words, answers, final answer, clue, status) so it can be checked before the admin publishes it.',
		inputSchema: {
			type: 'object',
			required: ['date', 'slot'],
			properties: {
				date: { type: 'string', description: 'yyyy-MM-dd' },
				slot: { type: 'string', enum: SLOT_ENUM }
			}
		},
		annotations: { readOnlyHint: true, openWorldHint: false }
	}
];

/** A picture argument as the upload body wants it: a download link. */
function fileLink(file) {
	if (!file) return null;
	if (typeof file === 'string') return file;
	return file.download_url || file.download_link || null;
}

/** The body the draft code expects, from the tool's arguments. */
function uploadBody(args) {
	const links = [fileLink(args.cartoon), fileLink(args.wordless)].filter(Boolean);
	return {
		date: args.date,
		slot: args.slot,
		text: args.text,
		quip: args.quip,
		clue: args.clue,
		answers: { words: args.words, final: args.final },
		openaiFileIdRefs: links.map((download_link) => ({ download_link }))
	};
}

function toolText(text, isError = false) {
	return { content: [{ type: 'text', text }], isError };
}

/**
 * Handles one JSON-RPC message. [tools] runs the tools:
 * { upload(args), list(args), get(args) }, each returning plain text.
 * Returns the response object, or null for a notification (no answer).
 */
async function handleRpc(msg, tools) {
	if (!msg || msg.jsonrpc !== '2.0' || typeof msg.method !== 'string') {
		return { jsonrpc: '2.0', id: msg && msg.id !== undefined ? msg.id : null, error: { code: -32600, message: 'Invalid request' } };
	}
	const hasId = msg.id !== undefined && msg.id !== null;
	const ok = (result) => ({ jsonrpc: '2.0', id: msg.id, result });
	const fail = (code, message) => ({ jsonrpc: '2.0', id: msg.id, error: { code, message } });
	if (!hasId) return null; // notifications/initialized and friends

	switch (msg.method) {
		case 'initialize': {
			const asked = msg.params && msg.params.protocolVersion;
			return ok({
				protocolVersion: PROTOCOLS.includes(asked) ? asked : PROTOCOLS[0],
				capabilities: { tools: { listChanged: false } },
				serverInfo: { name: 'blujem-admin', title: 'BluJem puzzle admin', version: '1.0.0' },
				instructions: 'Uploads BluJem puzzles as drafts. An admin checks and publishes them on the admin page.'
			});
		}
		case 'ping':
			return ok({});
		case 'tools/list':
			return ok({ tools: TOOLS });
		case 'tools/call': {
			const name = msg.params && msg.params.name;
			const args = (msg.params && msg.params.arguments) || {};
			const run = { upload_puzzle: tools.upload, list_puzzles: tools.list, get_puzzle: tools.get }[name];
			if (!run) return fail(-32602, `Unknown tool: ${name}`);
			try {
				return ok(await run(args));
			} catch (e) {
				return ok(toolText('Something went wrong on the BluJem server. Try again in a moment.', true));
			}
		}
		default:
			return fail(-32601, `Method not found: ${msg.method}`);
	}
}

module.exports = { handleRpc, uploadBody, toolText, fileLink, TOOLS, PROTOCOLS };
