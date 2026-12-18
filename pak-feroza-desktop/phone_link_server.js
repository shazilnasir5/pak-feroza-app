// Pak Feroza — phone link server (desktop only).
// Lets the phone app send scanned barcodes to the laptop over the same
// Wi-Fi, so the user can scan with his phone and the barcode lands in
// the laptop app's Scan field. No accounts, no cloud, no Bluetooth:
// plain HTTP on the local network, guarded by a 4-digit pairing code
// that is random every time the desktop app starts.
//
// Endpoints (all JSON, CORS open — the Flutter web app runs from file://):
//   GET  /info    -> {code, lanIp, port, queued}
//   POST /scan    -> {code, barcode}  (403 on wrong code, else queued)
//   GET  /pending -> {codes}  (drains the queue)
// If the port is taken, the server logs and stays off — the app keeps
// working, phone link just shows as unavailable.
const http = require('http');
const os = require('os');

const PHONE_LINK_PORT = 47291;

function lanIp() {
  const ifs = os.networkInterfaces();
  for (const list of Object.values(ifs)) {
    for (const a of list || []) {
      if (a.family === 'IPv4' && !a.internal) return a.address;
    }
  }
  return null;
}

function startPhoneLinkServer() {
  const code = String(Math.floor(1000 + Math.random() * 9000));
  const queue = [];
  const server = http.createServer((req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }
    let pathname = '/';
    try {
      pathname = new URL(req.url || '/', 'http://127.0.0.1').pathname;
    } catch (_) {
      pathname = '/';
    }
    if (req.method === 'GET' && pathname === '/info') {
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ code, lanIp: lanIp(), port: PHONE_LINK_PORT, queued: queue.length }));
      return;
    }
    if (req.method === 'GET' && pathname === '/pending') {
      const codes = queue.splice(0, queue.length);
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ codes }));
      return;
    }
    if (req.method === 'POST' && pathname === '/scan') {
      let body = '';
      req.on('data', (c) => {
        body += c;
        if (body.length > 4096) req.destroy();
      });
      req.on('end', () => {
        let parsed = null;
        try {
          parsed = JSON.parse(body);
        } catch (_) {
          parsed = null;
        }
        if (
          !parsed ||
          parsed.code !== code ||
          typeof parsed.barcode !== 'string' ||
          !parsed.barcode.trim()
        ) {
          res.writeHead(403, { 'Content-Type': 'application/json' });
          res.end(JSON.stringify({ ok: false, error: 'wrong code' }));
          return;
        }
        queue.push(parsed.barcode.trim());
        res.writeHead(200, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ ok: true }));
      });
      return;
    }
    res.writeHead(404, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: false, error: 'not found' }));
  });
  server.on('error', (err) => {
    // Port taken ya bind fail — app chalta rahe, phone link bas off rahega.
    console.error('Phone link server failed to start:', err.message);
  });
  server.listen(PHONE_LINK_PORT, '0.0.0.0');
  return { server, code, port: PHONE_LINK_PORT };
}

if (require.main === module) {
  const { code, port } = startPhoneLinkServer();
  console.log(`Phone link server on port ${port}, code ${code}`);
}

module.exports = { startPhoneLinkServer, PHONE_LINK_PORT };
