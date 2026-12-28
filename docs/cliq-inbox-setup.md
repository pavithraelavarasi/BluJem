# BluJemChat: the team's Cliq channel as an inbox

Someone in the team channel writes `@BluJemChat bug: the hint pill overlaps`.
The bot saves it as a row in the `Requests` table and answers
"Got it, logged as bug #12." Nothing else happens: no code runs, the game and
the players are not touched. Triage (todo / bug / feature) and any work on the
app come later and only with the admin's say-so.

Only people listed in `CLIQ_INBOX_ALLOW` are accepted. Chat text is stored as
plain text and never run.

## 1. Data Store table (Development)

Create a table `Requests` with these columns (all Text / VarChar unless noted):

| Column      | Notes                                   |
| ----------- | --------------------------------------- |
| Sender      | the sender's Cliq email                 |
| SenderName  |                                         |
| Text        | Var Char 2000 (or Text)                 |
| Kind        | `bug`, `todo`, `feature`, or empty      |
| Status      | `new` when saved                        |
| MessageId   | the Cliq message id, to avoid doubles   |

## 2. Settings in `catalyst/functions/jumble_data/catalyst-config.json`

- `CLIQ_INBOX_KEY`: already generated; the bot sends it. Keep it secret.
- `CLIQ_INBOX_ALLOW`: Cliq email addresses allowed to log requests, comma
  separated (for example `you@zohocorp.com,rajendran@zohocorp.com`).

Then deploy: `tools/deploy_jambav.sh jumble_data`.

The address the bot calls:

    https://blujem-60058535742.development.catalystserverless.in/server/jumble_data/execute/cliq-inbox

## 3. The bot in Cliq

1. Cliq, Bots & Tools, Bots, Create Bot. Name: **BluJemChat**. Add it to the
   team channel.
2. Open the bot's **Mention Handler** and paste the script below. Put the
   function's address and `CLIQ_INBOX_KEY` where marked.

```deluge
// Mention Handler: runs when someone @mentions BluJemChat in a channel.
headers = Map();
headers.put("x-blujem-key", "PASTE_CLIQ_INBOX_KEY_HERE");
headers.put("Content-Type", "application/json");

payload = Map();
payload.put("sender", user.get("email_id"));
payload.put("name", user.get("first_name") + " " + ifnull(user.get("last_name"), ""));
payload.put("text", message);
payload.put("messageId", ifnull(message_id, ""));

answer = invokeurl
[
	url :"PASTE_THE_ADDRESS_ABOVE_HERE"
	type :POST
	parameters :payload.toString()
	headers :headers
];

reply = Map();
reply.put("text", ifnull(answer.get("text"), "Sorry, I could not log that."));
return reply;
```

If your Cliq's mention handler names the variables differently (`mentions`,
`chat`, `message`), keep `user` and `message` as they are shown in the handler's
parameter list.

## 4. Try it

In the channel: `@BluJemChat todo: test`. The bot should answer
"Got it, logged as todo #1." and the row should show in `Requests`. A message
from someone not in the list gets "Only the BluJem team can add requests here."
and is not saved.
