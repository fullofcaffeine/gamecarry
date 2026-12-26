// An empty Electron window. `terminal.mjs` draws the terminal picture in it.
const { app, BrowserWindow } = require('electron');

void app.whenReady().then(() => {
  const window = new BrowserWindow({
    useContentSize: true,
    width: 880,
    height: 380,
    frame: false,
  });
  return window.loadURL('about:blank');
});
