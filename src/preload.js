const { contextBridge, ipcRenderer } = require("electron");

contextBridge.exposeInMainWorld("ourlyrics", {
    getCurrentTrackState: () =>
        ipcRenderer.invoke("getCurrentTrackState")
});
