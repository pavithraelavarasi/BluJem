# The team's Cliq channel as a silent inbox

No bot, no @mention, nothing posted in the channel. A timer in Catalyst asks
Cliq every few minutes what was posted in the channel **JP - BluJem** since the
last look, and keeps the messages of the allowed people in a `Requests` table.
A message starting `bug:`, `todo:` or `feature:` is labelled that way; the rest
get their label when they are triaged.

It only reads Cliq and writes `Requests` rows. The game, the puzzles and the
players are not touched, and chat text is stored as plain text, never run.
Messages from anyone not on the allowlist are not stored.

## 1. Data Store table `Requests` (Development)

| Column      | Type                    |
| ----------- | ----------------------- |
| Sender      | Var Char (Cliq user id) |
| SenderName  | Var Char                |
| Text        | Var Char 2000           |
| Kind        | Var Char (`bug`, `todo`, `feature` or empty) |
| Status      | Var Char (`new` when saved) |
| MessageId   | Var Char                |
| SentAt      | Big Int (Cliq's time, ms) |

## 2. A Zoho Self Client that can read the channel (you do this)

1. Open the Zoho API console for India (api-console.zoho.in), Jambav org
   account, and add a **Self Client**.
2. Generate a grant code with scopes `ZohoCliq.Messages.READ,ZohoCliq.Channels.READ`,
   10 minutes, any description.
3. Exchange the code for a refresh token (Postman or curl, on
   `https://accounts.zoho.in/oauth/v2/token`, `grant_type=authorization_code`).
4. Put these in `catalyst/functions/jumble_data/catalyst-config.json` yourself
   (gitignored; never paste them in chat): `CLIQ_READ_CLIENT_ID`,
   `CLIQ_READ_CLIENT_SECRET`, `CLIQ_READ_REFRESH_TOKEN`.

The token reads as the account that created it, so use an account that is in
the channel, and keep these three values secret. Only the one channel named in
`CLIQ_CHANNEL_NAME` is ever asked for.

## 3. Who is allowed

`CLIQ_INBOX_ALLOW` is a comma separated list of Cliq **user ids**. Leave it
empty first: the timer then keeps nothing and its answer lists the people it
saw in the channel with their ids, so you can pick yours and Rajendran's.

## 4. The timer

Deploy (`tools/deploy_jambav.sh jumble_data`), then in the Catalyst console add
a Cron job on Development calling

    https://blujem-60058535742.development.catalystserverless.in/server/jumble_data/execute/cron/cliq-inbox

every 5 minutes, with the same key as the puzzle timer (`CRON_KEY`, header
`x-cron-key` or `?key=`). Its answer is `{ "saved": n, "otherSenders": [...] }`.
The first look goes back `CLIQ_INBOX_START_HOURS` (24) hours.
