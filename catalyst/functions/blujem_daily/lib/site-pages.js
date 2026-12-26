'use strict';

/**
 * BluJem's public web pages: a home page, the privacy policy and the app
 * download page. Google needs
 * both linked from the OAuth consent screen before "Continue with Google" can
 * be opened to every account, and they must sit on an authorised domain, so
 * they are served from here rather than hosted elsewhere.
 */

const CONTACT = 'pavithrabeus2001@gmail.com';
const UPDATED = '27 October 2026';

function page(title, body) {
	return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title>
<style>
	:root { --bg: #faf6ee; --ink: #1d1b16; --soft: #5c5648; --line: #e3dccb; --accent: #9a4a12; }
	@media (prefers-color-scheme: dark) {
		:root { --bg: #17150f; --ink: #f2ede1; --soft: #b9b1a0; --line: #3a352a; --accent: #e59a5c; }
	}
	body { margin: 0; background: var(--bg); color: var(--ink);
		font: 17px/1.6 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
	main { max-width: 680px; margin: 0 auto; padding: 40px 16px 64px; }
	h1 { font-family: Georgia, serif; font-size: 2.2rem; margin: 0 0 4px; }
	h2 { font-size: 1.15rem; margin: 32px 0 8px; }
	p, li { color: var(--soft); }
	a { color: var(--accent); }
	.tag { color: var(--soft); margin: 0 0 24px; }
	.button { display: inline-block; padding: 14px 26px; border-radius: 999px; background: #1e6fe0; color: #fff;
		font-weight: 600; text-decoration: none; }
	footer { margin-top: 48px; padding-top: 16px; border-top: 1px solid var(--line); font-size: .9rem; color: var(--soft); }
</style>
</head>
<body><main>
${body}
<footer><a href="home">BluJem</a> · <a href="privacy">Privacy policy</a> · <a href="mailto:${CONTACT}">${CONTACT}</a></footer>
</main></body>
</html>`;
}

const HOME = page('BluJem', `
<h1>BluJem</h1>
<p class="tag">BluJem: a daily word puzzle game.</p>
<p>Every day brings three new puzzles (morning, afternoon and night, Sundays too): unscramble four scrambled words, then use the circled letters to solve the riddle that goes with the cartoon.</p>
<ul>
	<li>Tap the letters in the order of the word, or drag a letter to where it goes.</li>
	<li>Shake the phone to mix the letters again.</li>
	<li>Use a hint when you are stuck, and beat the clock for more points.</li>
	<li>Keep your streak, see your history, and climb the leaderboard.</li>
</ul>
<p>Sign in with an email and password, with Google, or with Zoho. Your account works on any phone you sign in from.</p>
<p>Questions or feedback: <a href="mailto:${CONTACT}">${CONTACT}</a></p>
`);

const PRIVACY = page('BluJem Privacy Policy', `
<h1>Privacy policy</h1>
<p class="tag">BluJem · last updated ${UPDATED}</p>

<p>This policy explains what BluJem collects when you play, why, and what you can ask us to do with it.</p>

<h2>What we collect</h2>
<ul>
	<li><strong>Account details:</strong> your name, email address and a username. If you sign up with a password, we store only a salted hash of it, never the password itself.</li>
	<li><strong>Google or Zoho sign-in:</strong> if you choose one of these, we receive your name and email address from that provider to create or find your BluJem account. We do not receive your Google or Zoho password and do not access anything else in those accounts.</li>
	<li><strong>Game data:</strong> the puzzles you finish, your scores, times, hints used and streaks.</li>
</ul>
<p>We do not collect your location, contacts, photos or advertising identifiers, and there are no ads or in-app purchases.</p>

<h2>How we use it</h2>
<ul>
	<li>To sign you in and keep your progress across phones.</li>
	<li>To show the leaderboard. It shows only your username, never your name or email address.</li>
	<li>To answer you if you contact us.</li>
</ul>
<p>We do not sell your data or share it with advertisers.</p>

<h2>Where it is stored</h2>
<p>Your account and game data are stored on Zoho Catalyst, the cloud service that runs BluJem's backend. Hints are produced by a Zoho Zia AI agent, which is sent only the puzzle's words, not your personal details.</p>

<h2>Keeping and deleting your data</h2>
<p>We keep your account while you use BluJem. To delete your account and all your game data, email <a href="mailto:${CONTACT}">${CONTACT}</a> from the address you signed up with, and we will delete it within 30 days.</p>

<h2>Children</h2>
<p>BluJem is not directed at children under 13, and we do not knowingly collect their personal data.</p>

<h2>Changes</h2>
<p>If this policy changes, we will update the date at the top of this page.</p>

<h2>Contact</h2>
<p><a href="mailto:${CONTACT}">${CONTACT}</a></p>
`);

// Where the QR code on a shared "win" card leads: a bright page of its own,
// in the app's colours. The button goes through download-apk, which signs a
// fresh link to the latest release each time.
const DOWNLOAD = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#2b1d7a">
<title>Get BluJem — three new puzzles every day</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Nunito:wght@500;700;800&display=swap" rel="stylesheet">
<style>
	:root {
		--pink: #ff4f8b; --green: #22c96b; --blue: #2e9bff; --yellow: #ffd23f; --purple: #8b5cf6; --orange: #ff8a3d;
		--ink: #1b1640; --soft: #5a5480; --card: #ffffff;
	}
	* { box-sizing: border-box; }
	html, body { margin: 0; }
	body {
		min-height: 100vh; color: var(--ink); overflow-x: hidden;
		font: 17px/1.55 Nunito, -apple-system, "Segoe UI", Roboto, sans-serif;
		background:
			radial-gradient(circle at 12% 8%, rgba(255,79,139,.55), transparent 32%),
			radial-gradient(circle at 92% 18%, rgba(255,210,63,.55), transparent 30%),
			radial-gradient(circle at 8% 78%, rgba(34,201,107,.45), transparent 30%),
			radial-gradient(circle at 95% 88%, rgba(46,155,255,.55), transparent 32%),
			linear-gradient(160deg, #3a1fa8 0%, #2b1d7a 45%, #16135a 100%);
	}
	main { max-width: 560px; margin: 0 auto; padding: 36px 16px 48px; position: relative; }

	/* The name in letter tiles, like the game's own rows */
	.logo { display: flex; justify-content: center; gap: 8px; margin: 8px 0 18px; flex-wrap: wrap; }
	.tile {
		width: 52px; height: 58px; border-radius: 14px; display: grid; place-items: center;
		font: 700 34px/1 Fredoka, sans-serif; color: #fff; text-shadow: 0 2px 0 rgba(0,0,0,.18);
		box-shadow: 0 6px 0 rgba(0,0,0,.22), inset 0 -4px 0 rgba(0,0,0,.12);
		animation: drop .7s cubic-bezier(.2,1.4,.4,1) both;
	}
	.tile:nth-child(1) { background: var(--pink); animation-delay: .05s; }
	.tile:nth-child(2) { background: var(--orange); animation-delay: .12s; }
	.tile:nth-child(3) { background: var(--yellow); color: var(--ink); text-shadow: none; animation-delay: .19s; }
	.tile:nth-child(4) { background: var(--green); animation-delay: .26s; }
	.tile:nth-child(5) { background: var(--blue); animation-delay: .33s; }
	.tile:nth-child(6) { background: var(--purple); animation-delay: .40s; }
	@keyframes drop { from { transform: translateY(-60px) rotate(-12deg); opacity: 0; } to { transform: none; opacity: 1; } }
	@media (max-width: 380px) { .tile { width: 44px; height: 50px; font-size: 28px; } }

	h1 { font: 700 2.1rem/1.15 Fredoka, sans-serif; color: #fff; text-align: center; margin: 0 0 8px; }
	h1 span { color: var(--yellow); }
	.tag { text-align: center; color: #e4ddff; font-size: 1.1rem; margin: 0 0 22px; }
	.free {
		display: block; width: max-content; margin: 0 auto 26px; padding: 6px 16px; border-radius: 999px;
		background: var(--yellow); color: var(--ink); font: 700 1rem Fredoka, sans-serif;
		box-shadow: 0 4px 0 #c99a00; transform: rotate(-2deg);
	}

	.card {
		background: var(--card); border-radius: 24px; padding: 22px 20px; margin: 0 0 18px;
		box-shadow: 0 12px 30px rgba(10,5,60,.35);
	}
	.card h2 { font: 700 1.35rem Fredoka, sans-serif; margin: 0 0 14px; display: flex; align-items: center; gap: 10px; }
	.badge { width: 38px; height: 38px; border-radius: 12px; display: grid; place-items: center; font-size: 20px; flex: none; }

	.button {
		display: flex; align-items: center; justify-content: center; gap: 10px; width: 100%;
		padding: 16px 20px; border-radius: 18px; text-decoration: none; color: #fff;
		font: 700 1.15rem Fredoka, sans-serif; transition: transform .12s;
	}
	.button:active { transform: translateY(3px); }
	.android { background: linear-gradient(135deg, #2bd87a, #14a85a); box-shadow: 0 6px 0 #0d7d42; }
	.iphone { background: linear-gradient(135deg, #4aa8ff, #2563eb); box-shadow: 0 6px 0 #1a45a8; }

	ol { list-style: none; counter-reset: step; padding: 0; margin: 18px 0 0; }
	ol li { counter-increment: step; position: relative; padding: 0 0 12px 44px; color: var(--soft); }
	ol li::before {
		content: counter(step); position: absolute; left: 0; top: -1px; width: 30px; height: 30px; border-radius: 50%;
		display: grid; place-items: center; color: #fff; font: 700 .95rem Fredoka, sans-serif;
	}
	.steps-green li::before { background: var(--green); }
	.steps-blue li::before { background: var(--blue); }
	strong { color: var(--ink); }
	.note { margin: 4px 0 0; font-size: .95rem; color: var(--soft); }

	.how { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin: 0 0 18px; }
	.how div { border-radius: 18px; padding: 14px 10px; text-align: center; color: #fff; font: 600 .95rem/1.25 Fredoka, sans-serif; }
	.how b { display: block; font-size: 28px; margin-bottom: 6px; }
	.how div:nth-child(1) { background: var(--pink); }
	.how div:nth-child(2) { background: var(--orange); }
	.how div:nth-child(3) { background: var(--purple); }

	.slots { display: flex; gap: 8px; justify-content: center; flex-wrap: wrap; margin: 0 0 26px; }
	.slots span { padding: 8px 14px; border-radius: 999px; background: rgba(255,255,255,.14); color: #fff;
		font: 600 .95rem Fredoka, sans-serif; border: 1px solid rgba(255,255,255,.25); }

	footer { text-align: center; color: #cfc6ff; font-size: .9rem; margin-top: 28px; }
	footer a { color: var(--yellow); }
	@media (prefers-reduced-motion: reduce) { .tile { animation: none; } }
</style>
</head>
<body><main>
	<div class="logo" aria-label="BluJem"><span class="tile">B</span><span class="tile">L</span><span class="tile">U</span><span class="tile">J</span><span class="tile">E</span><span class="tile">M</span></div>
	<h1>Unscramble. Crack it. <span>Brag.</span></h1>
	<p class="tag">Four scrambled words and a cartoon riddle — three new puzzles every day!</p>
	<span class="free">Free to play</span>

	<div class="how">
		<div><b>🔤</b>Fix the four words</div>
		<div><b>🖼️</b>Solve the cartoon</div>
		<div><b>⏱️</b>Beat the clock</div>
	</div>
	<div class="slots"><span>☀️ Morning</span><span>🌤️ Afternoon</span><span>🌙 Night</span></div>

	<section class="card">
		<h2><span class="badge" style="background:#dcfbe8">🤖</span>On Android</h2>
		<a class="button android" href="download-apk">⬇ Download BluJem</a>
		<ol class="steps-green">
			<li>Tap <strong>Download BluJem</strong>.</li>
			<li>Open the file. If Android asks, allow installing apps from your browser.</li>
			<li>Tap <strong>Install</strong>, open BluJem and sign in.</li>
		</ol>
		<p class="note">After that, the app keeps itself up to date.</p>
	</section>

	<section class="card">
		<h2><span class="badge" style="background:#dcecff">🍎</span>On iPhone</h2>
		<a class="button iphone" href="https://testflight.apple.com/join/RsetbfTj">Get it on TestFlight</a>
		<ol class="steps-blue">
			<li>Install Apple's free <strong>TestFlight</strong> app if you don't have it.</li>
			<li>Tap <strong>Get it on TestFlight</strong>, then <strong>Accept</strong> and <strong>Install</strong>.</li>
			<li>New versions show up in TestFlight — just tap <strong>Update</strong>.</li>
		</ol>
	</section>

	<footer><a href="home">About BluJem</a> · <a href="privacy">Privacy policy</a> · <a href="mailto:${CONTACT}">Contact</a></footer>
</main></body>
</html>`;

const PAGES = { home: HOME, privacy: PRIVACY, download: DOWNLOAD };

/** The page for [route], or null when it isn't one of these. */
function sitePage(route) {
	return Object.prototype.hasOwnProperty.call(PAGES, route) ? PAGES[route] : null;
}

module.exports = { sitePage };
