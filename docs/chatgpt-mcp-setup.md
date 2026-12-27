# BluJem MCP connector for ChatGPT

Lets the puzzle admin's ChatGPT upload puzzles as **drafts** (never publishes).
An admin still checks and presses Publish on the admin page.

**URL** (Development, then Production after the move):

    https://blujem-60058535742.development.catalystserverless.in/server/jumble_data/execute/mcp

Tools: `upload_puzzle`, `list_puzzles`, `get_puzzle`. Pictures are passed as
ChatGPT file parameters (`cartoon`, `wordless`).

**Sign-in:** the connector key `MCP_KEY`, set on `jumble_data` (kept in the
gitignored `catalyst-config.json`, never in git). Sent as header
`x-blujem-key` or `?key=<key>` on the address (not `Authorization: Bearer`:
Catalyst's gateway takes that header for its own OAuth and rejects it). ChatGPT's "No authentication" connectors can only use `?key=`, so the
admin types `<URL>?key=<key>` as the server address. Share the bare URL with
the sysadmin team; give the key only to the admin. To cut access off, change
`MCP_KEY` and redeploy.

**Deploy:** `tools/deploy_jambav.sh jumble_data`.

**Check it works:**

    curl -s -X POST "<URL>" -H "x-blujem-key: $MCP_KEY" \
      -H 'Content-Type: application/json' \
      -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
