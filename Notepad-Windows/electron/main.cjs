const { app, BrowserWindow, Menu, dialog, ipcMain } = require('electron');
const path = require('path');
const fs = require('fs');
const { execFile } = require('child_process');
const iconv = require('iconv-lite');

let mainWindow = null;

function getSessionPath() {
  return path.join(app.getPath('userData'), 'session.json');
}

function isValidUtf8(buf) {
  try {
    const decoder = new TextDecoder('utf-8', { fatal: true });
    decoder.decode(buf);
    return true;
  } catch {
    return false;
  }
}

function decodeBuffer(buf, preferred) {
  if (preferred === 'gb18030') {
    return { text: iconv.decode(buf, 'gb18030'), encoding: 'gb18030' };
  }
  if (preferred === 'utf-8') {
    return { text: buf.toString('utf8'), encoding: 'utf-8' };
  }
  if (isValidUtf8(buf)) {
    return { text: buf.toString('utf8'), encoding: 'utf-8' };
  }
  return { text: iconv.decode(buf, 'gb18030'), encoding: 'gb18030' };
}

function encodeText(text, encoding, eol) {
  const normalized = eol === 'CRLF' ? text.replace(/\r?\n/g, '\r\n') : text.replace(/\r\n/g, '\n');
  if (encoding === 'gb18030') {
    return iconv.encode(normalized, 'gb18030');
  }
  return Buffer.from(normalized, 'utf8');
}

function readTextFile(filePath, preferredEncoding) {
  const buf = fs.readFileSync(filePath);
  const { text, encoding } = decodeBuffer(buf, preferredEncoding);
  const eol = text.includes('\r\n') ? 'CRLF' : 'LF';
  return {
    filePath,
    title: path.basename(filePath),
    content: text.replace(/\r\n/g, '\n'),
    encoding,
    eol
  };
}

function sendMenuAction(action, payload) {
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send('menu-action', { action, payload });
  }
}

function runReg(args) {
  return new Promise((resolve, reject) => {
    execFile('reg.exe', args, { windowsHide: true }, (err, stdout, stderr) => {
      if (err) reject(new Error(stderr || err.message));
      else resolve(stdout);
    });
  });
}

async function installWindowsDesktopNewTxt() {
  if (process.platform !== 'win32') {
    dialog.showMessageBox(mainWindow, {
      type: 'info',
      title: '仅限 Windows',
      message: '桌面右键「新建 TXT 文件」注册表功能请在 Windows 系统下运行本程序后点击安装。'
    });
    return;
  }
  try {
    const exePath = process.execPath;
    const helperDir = path.join(app.getPath('userData'), 'scripts');
    fs.mkdirSync(helperDir, { recursive: true });
    const psScriptPath = path.join(helperDir, 'new-txt.ps1');
    const psContent = [
      'param([string]$Dir)',
      'if (-not $Dir) { $Dir = [Environment]::GetFolderPath("Desktop") }',
      '$target = Join-Path $Dir "新建文本文档.txt"',
      '$n = 2',
      'while (Test-Path $target) {',
      '  $target = Join-Path $Dir ("新建文本文档 " + $n + ".txt")',
      '  $n++',
      '}',
      'New-Item -Path $target -ItemType File -Force | Out-Null',
      `Start-Process -FilePath "${exePath.replace(/"/g, '""')}" -ArgumentList @($target)`
    ].join('\r\n');
    fs.writeFileSync(psScriptPath, psContent, 'utf8');

    const cmd = `powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "${psScriptPath}" "%V"`;
    const bgKey = 'HKCU\\Software\\Classes\\Directory\\Background\\shell\\NotepadNewTxt';
    await runReg(['add', bgKey, '/ve', '/d', '新建 TXT 文件（记事本）', '/f']);
    await runReg(['add', bgKey, '/v', 'Icon', '/d', `${exePath},0`, '/f']);
    await runReg(['add', `${bgKey}\\command`, '/ve', '/d', cmd, '/f']);

    dialog.showMessageBox(mainWindow, {
      type: 'info',
      title: '安装成功',
      message: '已添加 Windows 桌面/文件夹一级右键「新建 TXT 文件（记事本）」。\n\n在桌面或任意文件夹空白处点击右键即可直接创建并用记事本打开（Windows 11 若折叠了右键菜单，可点「显示更多选项」或按 Shift+右键）。'
    });
  } catch (err) {
    dialog.showErrorBox('安装失败', String(err.message || err));
  }
}

async function uninstallWindowsDesktopNewTxt() {
  if (process.platform !== 'win32') return;
  try {
    await runReg(['delete', 'HKCU\\Software\\Classes\\Directory\\Background\\shell\\NotepadNewTxt', '/f']);
    dialog.showMessageBox(mainWindow, {
      type: 'info',
      title: '已卸载',
      message: '已移除桌面右键「新建 TXT 文件（记事本）」。'
    });
  } catch (err) {
    dialog.showErrorBox('卸载失败', String(err.message || err));
  }
}

function buildAppMenu() {
  const template = [
    {
      label: '文件',
      submenu: [
        { label: '新建标签页', accelerator: 'CmdOrCtrl+N', click: () => sendMenuAction('new-tab') },
        { label: '打开文件…', accelerator: 'CmdOrCtrl+O', click: () => sendMenuAction('open-file') },
        { type: 'separator' },
        { label: '保存', accelerator: 'CmdOrCtrl+S', click: () => sendMenuAction('save') },
        { label: '另存为…', accelerator: 'CmdOrCtrl+Shift+S', click: () => sendMenuAction('save-as') },
        { type: 'separator' },
        { label: '关闭当前标签', accelerator: 'CmdOrCtrl+W', click: () => sendMenuAction('close-tab') },
        { type: 'separator' },
        { label: '安装桌面右键「新建 TXT 文件」…', click: () => installWindowsDesktopNewTxt() },
        { label: '卸载桌面右键「新建 TXT 文件」', click: () => uninstallWindowsDesktopNewTxt() },
        { type: 'separator' },
        { label: '退出', accelerator: 'Alt+F4', role: 'quit' }
      ]
    },
    {
      label: '编辑',
      submenu: [
        { label: '撤销', role: 'undo' },
        { label: '重做', role: 'redo' },
        { type: 'separator' },
        { label: '剪切', role: 'cut' },
        { label: '复制', role: 'copy' },
        { label: '粘贴', role: 'paste' },
        { label: '全选', role: 'selectAll' }
      ]
    },
    {
      label: '行操作',
      submenu: [
        { label: '去除重复行', click: () => sendMenuAction('line-op', 'dedupe') },
        { label: '删除空行', click: () => sendMenuAction('line-op', 'remove-empty') },
        { type: 'separator' },
        { label: '行升序排列 (A→Z)', click: () => sendMenuAction('line-op', 'sort-asc') },
        { label: '行降序排列 (Z→A)', click: () => sendMenuAction('line-op', 'sort-desc') },
        { type: 'separator' },
        { label: '列编辑器（前缀 / 后缀 / 编号）…', accelerator: 'Alt+C', click: () => sendMenuAction('open-column-modal') }
      ]
    },
    {
      label: '格式化',
      submenu: [
        { label: '格式化 JSON', accelerator: 'CmdOrCtrl+Shift+J', click: () => sendMenuAction('format', 'json-pretty') },
        { label: '压缩 JSON', accelerator: 'CmdOrCtrl+Alt+J', click: () => sendMenuAction('format', 'json-minify') },
        { type: 'separator' },
        { label: 'Base64 编码', click: () => sendMenuAction('transform', 'base64-encode') },
        { label: 'Base64 解码', click: () => sendMenuAction('transform', 'base64-decode') },
        { label: 'URL 解码', click: () => sendMenuAction('transform', 'url-decode') },
        { label: 'Unix 时间戳转本地时间', click: () => sendMenuAction('transform', 'timestamp') }
      ]
    },
    {
      label: '视图',
      submenu: [
        { label: '命令面板…', accelerator: 'CmdOrCtrl+K', click: () => sendMenuAction('toggle-palette') },
        { label: '实时日志过滤视图', accelerator: 'CmdOrCtrl+L', click: () => sendMenuAction('toggle-filter') },
        { label: 'Markdown 分屏预览', accelerator: 'CmdOrCtrl+Shift+M', click: () => sendMenuAction('toggle-md-split') },
        { type: 'separator' },
        { label: '自动换行 (Word Wrap)', accelerator: 'Alt+Z', click: () => sendMenuAction('toggle-wrap') },
        { label: '放大字号', accelerator: 'CmdOrCtrl+=', click: () => sendMenuAction('zoom', 1) },
        { label: '缩小字号', accelerator: 'CmdOrCtrl+-', click: () => sendMenuAction('zoom', -1) },
        { label: '切换深色 / 浅色主题', click: () => sendMenuAction('toggle-theme') }
      ]
    }
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1120,
    height: 740,
    minWidth: 680,
    minHeight: 480,
    title: '记事本',
    backgroundColor: '#FFFFFF',
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false
    }
  });

  const devUrl = process.env.VITE_DEV_SERVER_URL;
  if (devUrl) {
    mainWindow.loadURL(devUrl);
  } else {
    mainWindow.loadFile(path.join(__dirname, '../dist/index.html'));
  }

  mainWindow.webContents.on('did-finish-load', () => {
    const fileArgs = process.argv.slice(app.isPackaged ? 1 : 2).filter((a) => !a.startsWith('-') && fs.existsSync(a) && fs.statSync(a).isFile());
    for (const f of fileArgs) {
      try {
        mainWindow.webContents.send('open-external-file', readTextFile(f));
      } catch {}
    }
  });
}

const gotLock = app.requestSingleInstanceLock();
if (!gotLock) {
  app.quit();
} else {
  app.on('second-instance', (_event, argv) => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore();
      mainWindow.focus();
      const fileArgs = argv.slice(app.isPackaged ? 1 : 2).filter((a) => !a.startsWith('-') && fs.existsSync(a) && fs.statSync(a).isFile());
      for (const f of fileArgs) {
        try {
          mainWindow.webContents.send('open-external-file', readTextFile(f));
        } catch {}
      }
    }
  });

  app.whenReady().then(() => {
    buildAppMenu();
    createWindow();
  });
}

app.on('window-all-closed', () => {
  app.quit();
});

ipcMain.handle('session:load', () => {
  try {
    const p = getSessionPath();
    if (!fs.existsSync(p)) return null;
    return JSON.parse(fs.readFileSync(p, 'utf8'));
  } catch {
    return null;
  }
});

ipcMain.handle('session:save', (_e, data) => {
  try {
    fs.writeFileSync(getSessionPath(), JSON.stringify(data), 'utf8');
    return true;
  } catch {
    return false;
  }
});

ipcMain.handle('file:open-dialog', async () => {
  const res = await dialog.showOpenDialog(mainWindow, {
    properties: ['openFile', 'multiSelections']
  });
  if (res.canceled || res.filePaths.length === 0) return [];
  return res.filePaths.map((p) => readTextFile(p));
});

ipcMain.handle('file:read', (_e, { filePath, encoding }) => {
  return readTextFile(filePath, encoding);
});

ipcMain.handle('file:save', async (_e, { filePath, content, encoding, eol, forceSaveAs, defaultName }) => {
  let target = filePath;
  if (!target || forceSaveAs) {
    const res = await dialog.showSaveDialog(mainWindow, {
      defaultPath: defaultName || '新建文本文档.txt'
    });
    if (res.canceled || !res.filePath) return null;
    target = res.filePath;
  }
  const buf = encodeText(content, encoding, eol);
  fs.writeFileSync(target, buf);
  return { filePath: target, title: path.basename(target) };
});

ipcMain.handle('win:install-context-menu', () => installWindowsDesktopNewTxt());
ipcMain.handle('win:uninstall-context-menu', () => uninstallWindowsDesktopNewTxt());
