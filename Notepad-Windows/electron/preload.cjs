const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('notepadAPI', {
  loadSession: () => ipcRenderer.invoke('session:load'),
  saveSession: (data) => ipcRenderer.invoke('session:save', data),
  openFileDialog: () => ipcRenderer.invoke('file:open-dialog'),
  readFile: (filePath, encoding) => ipcRenderer.invoke('file:read', { filePath, encoding }),
  saveFile: (payload) => ipcRenderer.invoke('file:save', payload),
  installContextMenu: () => ipcRenderer.invoke('win:install-context-menu'),
  uninstallContextMenu: () => ipcRenderer.invoke('win:uninstall-context-menu'),
  onMenuAction: (cb) => ipcRenderer.on('menu-action', (_e, msg) => cb(msg)),
  onOpenExternalFile: (cb) => ipcRenderer.on('open-external-file', (_e, file) => cb(file))
});
