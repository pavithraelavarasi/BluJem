# The team's Cliq channel as a silent inbox (local)

No bot, no @mention, nothing posted in the channel, nothing in the cloud. A
script on this Mac asks Cliq what was posted in the channel **JP - BluJem**
since the last look and appends the allowed people's messages to
`requests/inbox.jsonl` (gitignored: it is team chat). Claude reads that file,
triages each message (todo / bug / feature) and does the work on branches,
asking before anything is merged, built or deployed.

A message starting `bug:`, `todo:` or `feature:` is labelled that way when it is
filed; the rest get their label at triage. Messages from anyone not on the
allowlist are not stored. It only reads Cliq and writes local files; chat text is
never run.

Run it any time the Mac is on (messages posted while it is off are fetched at
the next run):

    node tools/cliq_inbox.js

It also runs by itself on weekdays at 10:00, 13:00, 16:00 and 19:00 (a launchd
job, `~/Library/LaunchAgents/com.blujem.cliqinbox.plist`, log in
`requests/cliq.log`) and shows a macOS notification when new messages were
filed. Cliq cannot push channel messages, so this is polling, not instant. To
look sooner, tell Claude "check cliq". To stop the schedule:

    launchctl bootout gui/$(id -u)/com.blujem.cliqinbox

## One-time setup (you do this; never paste the values in chat)

1. Zoho API console for India (api-console.zoho.in), signed in as an account
   that is a member of the channel: add a **Self Client**.
2. Generate a grant code with scopes
   `ZohoCliq.Messages.READ,ZohoCliq.Channels.READ` (10 minutes).
3. Exchange it for a refresh token (curl or Postman):
   `POST https://accounts.zoho.in/oauth/v2/token` with `grant_type=authorization_code`,
   the client id, client secret and the code.
4. Put `CLIQ_READ_CLIENT_ID`, `CLIQ_READ_CLIENT_SECRET` and
   `CLIQ_READ_REFRESH_TOKEN` in `tools/.env.cliq` (gitignored; the file exists
   with the channel name already set; `tools/cliq-inbox.env.example` shows the shape).

The token reads as the account that made it, so keep it on this Mac. Only the
channel in `CLIQ_CHANNEL_NAME` is ever asked for.

## Who is allowed

`CLIQ_INBOX_ALLOW` in `tools/.env.cliq` is a comma separated list of Cliq user
ids. `*` (the current setting) keeps everyone who posts in the channel. Empty keeps
nothing and prints the people it saw with their ids, to pick from; list ids to
keep only some people.
