// Pak Feroza — desktop Gmail sign-in, loopback OAuth server (Electron only).
//
// The Flutter web build runs from file://, whose origin Google/Firebase
// will not accept for the sign-in popup — so the Gmail button cannot use
// signInWithPopup on desktop. Instead this server does the standard
// desktop loopback flow (same shape as VS Code, Flutter tools, etc.):
//   1. The Flutter app calls GET /auth/start.
//   2. This server builds a Google authorization URL (PKCE, public
//      client — no client_secret) and opens it in the SYSTEM browser.
//   3. Google redirects to http://127.0.0.1:47292/auth/callback?code=...
//   4. This server exchanges the code for tokens (code_verifier) and
//      holds the ID token for ONE read via GET /auth/token.
//   5. The Flutter app signs in to Firebase with that ID token
//      (GoogleAuthProvider.credential) — no popup, no origin involved.
//
// The app itself stays served from file://, so existing desktop data
// (localStorage under the file:// origin) stays visible.
//
// CONSOLE STEP (one-time, not done by this server): the redirect URI
// http://127.0.0.1:47292/auth/callback must be added to the Authorized
// redirect URIs of the Web OAuth client in Google Cloud Console:
//   APIs & Services -> Credentials -> OAuth 2.0 Client IDs ->
//   635370275782-b83nb7oh9021v5kungt5fpljlmjk654h.apps.googleusercontent.com
//   -> Authorized redirect URIs -> Add URI -> Save.
// Until that is done Google answers the browser with
// "Error 400: redirect_uri_mismatch" and the app keeps waiting.
//
// Endpoints (all JSON unless noted, CORS open — the app runs from file://):
//   GET  /auth/ping     -> {ok, port}
//   GET  /auth/start    -> {ok, url}  (also opens the system browser)
//   GET  /auth/callback -> HTML "done, close this tab" (or an error page)
//   GET  /auth/token    -> {idToken} once, then {idToken: null}
//   GET  /auth/cancel   -> {ok}  (drops any pending state/token)
// Binds 127.0.0.1 ONLY (loopback — the token is never on the LAN).
// If the port is taken, the server logs and stays off — Gmail falls back
// to the old popup path and fails the same way it does today.
const http = require('http');
const https = require('https');
const crypto = require('crypto');

const AUTH_PORT = 47292;
// Web OAuth client of the Firebase project (google-services.json,
// client_type 3). A client ID is public, not a secret.
const GOOGLE_CLIENT_ID =
  '635370275782-b83nb7oh9021v5kungt5fpljlmjk654h.apps.googleusercontent.com';
const REDIRECT_URI = `http://127.0.0.1:${AUTH_PORT}/auth/callback`;
// Test override only: point the token exchange at a local fake server.
// Production always uses https://oauth2.googleapis.com/token.
const TOKEN_URL =
  process.env.PF_AUTH_TOKEN_URL || 'https://oauth2.googleapis.com/token';

function base64url(buf) {
  return Buffer.from(buf)
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

function postForm(url, params) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const body = new URLSearchParams(params).toString();
    const lib = u.protocol === 'http:' ? http : https;
    const req = lib.request(
      {
        method: 'POST',
        hostname: u.hostname,
        port: u.port || (u.protocol === 'http:' ? 80 : 443),
        path: u.pathname + u.search,
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Content-Length': Buffer.byteLength(body),
        },
        timeout: 15000,
      },
      (res) => {
        let data = '';
        res.on('data', (c) => {
          data += c;
        });
        res.on('end', () => resolve({ status: res.statusCode, body: data }));
      }
    );
    req.on('timeout', () => req.destroy(new Error('token exchange timed out')));
    req.on('error', reject);
    req.write(body);
    req.end();
  });
}

function startAuthServer() {
  // state -> {verifier, createdAt}; single-use, 10-minute expiry.
  const pending = new Map();
  // Single-slot ID token: {token, expiresAt}; one read, 5-minute expiry.
  let tokenSlot = null;

  const server = http.createServer(async (req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }
    let pathname = '/';
    let search = new URLSearchParams();
    try {
      const u = new URL(req.url || '/', 'http://127.0.0.1');
      pathname = u.pathname;
      search = u.searchParams;
    } catch (_) {
      pathname = '/';
    }
    const json = (code, obj) => {
      res.writeHead(code, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(obj));
    };
    const html = (code, title, body) => {
      res.writeHead(code, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(
        `<!DOCTYPE html><html><head><meta charset="utf-8"><title>${title}</title></head>` +
          `<body style="font-family:sans-serif;text-align:center;padding-top:15vh">` +
          `<h2>${title}</h2><p>${body}</p></body></html>`
      );
    };

    if (req.method === 'GET' && pathname === '/auth/ping') {
      json(200, { ok: true, port: AUTH_PORT });
      return;
    }
    if (req.method === 'GET' && pathname === '/auth/cancel') {
      pending.clear();
      tokenSlot = null;
      json(200, { ok: true });
      return;
    }
    if (req.method === 'GET' && pathname === '/auth/token') {
      const now = Date.now();
      if (tokenSlot && tokenSlot.expiresAt > now) {
        const token = tokenSlot.token;
        tokenSlot = null; // one read only
        json(200, { idToken: token });
      } else {
        tokenSlot = null;
        json(200, { idToken: null });
      }
      return;
    }
    if (req.method === 'GET' && pathname === '/auth/start') {
      // Drop expired states, then mint a fresh PKCE pair + state.
      const now = Date.now();
      for (const [s, v] of pending) {
        if (now - v.createdAt > 10 * 60 * 1000) pending.delete(s);
      }
      const verifier = base64url(crypto.randomBytes(32));
      const challenge = base64url(
        crypto.createHash('sha256').update(verifier).digest()
      );
      const state = base64url(crypto.randomBytes(16));
      pending.set(state, { verifier, createdAt: now });
      const authUrl =
        'https://accounts.google.com/o/oauth2/v2/auth?' +
        new URLSearchParams({
          client_id: GOOGLE_CLIENT_ID,
          redirect_uri: REDIRECT_URI,
          response_type: 'code',
          scope: 'openid email profile',
          code_challenge: challenge,
          code_challenge_method: 'S256',
          state,
          prompt: 'select_account',
        }).toString();
      try {
        // System browser (not an Electron window): the Google sign-in
        // page runs in the user's own browser.
        require('electron').shell.openExternal(authUrl);
      } catch (_) {
        // No shell (standalone test run) — the caller still gets the URL.
      }
      json(200, { ok: true, url: authUrl });
      return;
    }
    if (req.method === 'GET' && pathname === '/auth/callback') {
      const code = search.get('code');
      const state = search.get('state');
      const err = search.get('error');
      if (err) {
        html(400, 'Sign-in cancelled', 'Google sign-in was not completed.');
        return;
      }
      const entry = state ? pending.get(state) : null;
      if (!code || !entry) {
        html(400, 'Sign-in failed', 'Unknown or expired sign-in request.');
        return;
      }
      pending.delete(state);
      try {
        const { status, body } = await postForm(TOKEN_URL, {
          code,
          client_id: GOOGLE_CLIENT_ID,
          redirect_uri: REDIRECT_URI,
          grant_type: 'authorization_code',
          code_verifier: entry.verifier,
        });
        let data = null;
        try {
          data = JSON.parse(body);
        } catch (_) {
          data = null;
        }
        if (status !== 200 || !data || !data.id_token) {
          const why =
            (data && (data.error_description || data.error)) ||
            `Google answered with status ${status}.`;
          html(
            400,
            'Sign-in failed',
            `Could not finish Google sign-in: ${why} ` +
              'Close this tab and try again in Pak Feroza.'
          );
          return;
        }
        tokenSlot = { token: data.id_token, expiresAt: Date.now() + 5 * 60 * 1000 };
        html(
          200,
          'Sign-in complete',
          'You can close this tab and return to Pak Feroza.'
        );
      } catch (e) {
        html(
          502,
          'Sign-in failed',
          `Could not reach Google: ${e && e.message ? e.message : e}. ` +
            'Check your internet and try again in Pak Feroza.'
        );
      }
      return;
    }
    json(404, { ok: false, error: 'not found' });
  });
  server.on('error', (err) => {
    console.error('Auth server failed to start:', err.message);
  });
  server.listen(AUTH_PORT, '127.0.0.1');
  return { server, port: AUTH_PORT, redirectUri: REDIRECT_URI };
}

if (require.main === module) {
  const { port, redirectUri } = startAuthServer();
  console.log(`Auth server on 127.0.0.1:${port}, redirect ${redirectUri}`);
}

module.exports = { startAuthServer, AUTH_PORT, REDIRECT_URI, GOOGLE_CLIENT_ID };
