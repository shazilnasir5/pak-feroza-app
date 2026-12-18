// Pak Feroza — desktop shell (Electron).
// Loads the Flutter web build (app/index.html) from local files.
// No browser, no server: the app runs fully offline; Firebase is not
// configured for web, so cloud sync is unavailable and the app works
// in local-only mode (same as the web build).
const { app, BrowserWindow, Menu } = require('electron');
const path = require('path');
const { startPhoneLinkServer } = require('./phone_link_server');
const { startAuthServer } = require('./auth_server');

function createWindow() {
  const win = new BrowserWindow({
    width: 1280,
    height: 860,
    minWidth: 900,
    minHeight: 600,
    title: 'Pak Feroza',
    autoHideMenuBar: true,
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
    },
  });
  win.loadFile(path.join(__dirname, 'app', 'index.html'));
  // Keep the window usable if the app asks for fullscreen/camera etc.
  win.webContents.on('did-fail-load', (_e, code, desc) => {
    // eslint-disable-next-line no-console
    console.error('Failed to load app:', code, desc);
  });
}

app.whenReady().then(() => {
  Menu.setApplicationMenu(null);
  // Phone link: phone app se barcode laptop par bhejne ke liye local
  // server (port 47291). Fail ho to app phir bhi chalta hai.
  try {
    startPhoneLinkServer();
  } catch (err) {
    console.error('Phone link server failed to start:', err && err.message);
  }
  // Desktop Gmail sign-in: loopback OAuth server (port 47292, sirf
  // 127.0.0.1). Fail ho to Gmail button purana popup rasta try karta hai.
  try {
    startAuthServer();
  } catch (err) {
    console.error('Auth server failed to start:', err && err.message);
  }
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  app.quit();
});
