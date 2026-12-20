const { app, BrowserWindow, ipcMain } = require('electron');
const path = require('node:path');
const { exec } = require('node:child_process');
const { promisify } = require('node:util');

const controlScriptPath = path.join(__dirname, "..", "script", "control.ps1");

ipcMain.handle("getCurrentTrackState", async () => {
  return getCurrentTrack()
});


const execAsync = promisify(exec);

async function getCurrentTrack() {
    try {
        const { stdout } = await execAsync(
            `powershell.exe -NoProfile -File "${controlScriptPath}" state`
        );

        return JSON.parse(stdout);
    } catch (error) {
        console.error("Failed to get current track:", error);
        return null;
    }
}

const createWindow = () => {
  const win = new BrowserWindow({
    width: 800,
    height: 600,
    webPreferences: {
        preload: path.join(__dirname, "preload.js"),
        contextIsolation: true,
        nodeIntegration: false
    }
  })

  win.loadFile(path.join(__dirname, "../public/index.html"));
}

app.whenReady().then(() => {
  createWindow()
});
