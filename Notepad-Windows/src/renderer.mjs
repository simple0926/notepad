import { EditorState, Compartment } from '@codemirror/state';
import {
  EditorView,
  keymap,
  lineNumbers,
  highlightActiveLine,
  highlightActiveLineGutter,
  rectangularSelection,
  crosshairCursor
} from '@codemirror/view';
import { defaultKeymap, history, historyKeymap } from '@codemirror/commands';
import { searchKeymap, highlightSelectionMatches } from '@codemirror/search';
import { defaultHighlightStyle, syntaxHighlighting, bracketMatching } from '@codemirror/language';
import { markdown } from '@codemirror/lang-markdown';
import { json } from '@codemirror/lang-json';
import { javascript } from '@codemirror/lang-javascript';
import { python } from '@codemirror/lang-python';
import { sql } from '@codemirror/lang-sql';
import { xml } from '@codemirror/lang-xml';
import { marked } from 'marked';
import {
  detectLanguageFromFilename,
  nextAvailableNewTitle,
  closeTabState,
  deduplicateLines,
  removeEmptyLines,
  sortLines,
  formatJSON,
  filterLines,
  applyColumnInsert,
  convertUnixTimestamps
} from './core.mjs';

const api = window.notepadAPI;

const state = {
  tabs: [],
  activeId: null,
  mdMode: 'edit', // 'edit' | 'split' | 'preview'
  filterOpen: false,
  wordWrap: false,
  fontSize: 14,
  dark: false
};

const langCompartment = new Compartment();
const wrapCompartment = new Compartment();
const fontCompartment = new Compartment();

let editorView = null;
let saveTimer = null;

function languageExtension(lang) {
  switch (lang) {
    case 'markdown': return markdown();
    case 'json': return json();
    case 'javascript': return javascript({ typescript: true });
    case 'python': return python();
    case 'sql': return sql();
    case 'xml': return xml();
    default: return [];
  }
}

function getActiveTab() {
  return state.tabs.find((t) => t.id === state.activeId) || state.tabs[0];
}

function scheduleSessionSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    api?.saveSession({
      activeId: state.activeId,
      dark: state.dark,
      fontSize: state.fontSize,
      wordWrap: state.wordWrap,
      tabs: state.tabs
    });
  }, 400);
}

function createTab(overrides = {}) {
  return {
    id: `tab-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
    title: overrides.title || nextAvailableNewTitle(state.tabs.map((t) => t.title)),
    filePath: overrides.filePath || null,
    content: overrides.content || '',
    language: overrides.language || 'plaintext',
    encoding: overrides.encoding || 'utf-8',
    eol: overrides.eol || 'LF',
    dirty: Boolean(overrides.dirty)
  };
}

function mountEditor(tab) {
  const host = document.getElementById('editor-pane');
  if (editorView) {
    editorView.destroy();
    editorView = null;
  }

  const cmState = EditorState.create({
    doc: tab.content,
    extensions: [
      lineNumbers(),
      highlightActiveLineGutter(),
      highlightActiveLine(),
      history(),
      bracketMatching(),
      highlightSelectionMatches(),
      EditorState.allowMultipleSelections.of(true),
      rectangularSelection(),
      crosshairCursor(),
      syntaxHighlighting(defaultHighlightStyle, { fallback: true }),
      langCompartment.of(languageExtension(tab.language)),
      wrapCompartment.of(state.wordWrap ? EditorView.lineWrapping : []),
      fontCompartment.of(EditorView.theme({ '&': { fontSize: `${state.fontSize}px` } })),
      keymap.of([...defaultKeymap, ...historyKeymap, ...searchKeymap]),
      EditorView.updateListener.of((update) => {
        if (update.docChanged) {
          const active = getActiveTab();
          if (active) {
            active.content = update.state.doc.toString();
            active.dirty = true;
            renderTabs();
            updateStatusBar();
            if (active.language === 'markdown' && state.mdMode !== 'edit') {
              renderMarkdownPreview();
            }
            if (state.filterOpen) renderFilterResults();
            scheduleSessionSave();
          }
        }
        if (update.selectionSet) {
          updateStatusBar();
        }
      })
    ]
  });

  editorView = new EditorView({ state: cmState, parent: host });
  updateStatusBar();
}

function replaceEditorContent(newText) {
  if (!editorView) return;
  editorView.dispatch({
    changes: { from: 0, to: editorView.state.doc.length, insert: newText }
  });
}

function renderTabs() {
  const container = document.getElementById('tabs-container');
  container.innerHTML = '';
  for (const tab of state.tabs) {
    const el = document.createElement('div');
    el.className = `tab-item${tab.id === state.activeId ? ' active' : ''}`;
    el.onclick = () => selectTab(tab.id);

    if (tab.dirty) {
      const dot = document.createElement('span');
      dot.className = 'tab-dirty';
      el.appendChild(dot);
    }

    const title = document.createElement('span');
    title.className = 'tab-title';
    title.textContent = tab.title;
    el.appendChild(title);

    const closeBtn = document.createElement('button');
    closeBtn.className = 'tab-close';
    closeBtn.textContent = '×';
    closeBtn.onclick = (e) => {
      e.stopPropagation();
      closeTab(tab.id);
    };
    el.appendChild(closeBtn);
    container.appendChild(el);
  }
  updateMarkdownSwitcherVisibility();
}

function updateMarkdownSwitcherVisibility() {
  const tab = getActiveTab();
  const switcher = document.getElementById('md-switcher');
  const isMd = tab && tab.language === 'markdown';
  switcher.classList.toggle('hidden', !isMd);
  if (!isMd) {
    state.mdMode = 'edit';
  }
  applyWorkspaceLayout();
}

function applyWorkspaceLayout() {
  const editorPane = document.getElementById('editor-pane');
  const previewPane = document.getElementById('preview-pane');
  const filterPane = document.getElementById('filter-pane');
  const filterBar = document.getElementById('filter-bar');

  filterBar.classList.toggle('hidden', !state.filterOpen);
  if (state.filterOpen) {
    editorPane.classList.add('hidden');
    previewPane.classList.add('hidden');
    filterPane.classList.remove('hidden');
    renderFilterResults();
    return;
  }

  filterPane.classList.add('hidden');
  const tab = getActiveTab();
  const isMd = tab && tab.language === 'markdown';
  const mode = isMd ? state.mdMode : 'edit';

  document.querySelectorAll('.md-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.mdMode === mode);
  });

  if (mode === 'edit') {
    editorPane.classList.remove('hidden');
    previewPane.classList.add('hidden');
    previewPane.classList.remove('full-width');
  } else if (mode === 'split') {
    editorPane.classList.remove('hidden');
    previewPane.classList.remove('hidden');
    previewPane.classList.remove('full-width');
    renderMarkdownPreview();
  } else {
    editorPane.classList.add('hidden');
    previewPane.classList.remove('hidden');
    previewPane.classList.add('full-width');
    renderMarkdownPreview();
  }
}

function renderMarkdownPreview() {
  const tab = getActiveTab();
  const previewPane = document.getElementById('preview-pane');
  if (!tab) return;
  previewPane.innerHTML = marked.parse(tab.content || '', { gfm: true, breaks: true });
}

function renderFilterResults() {
  const tab = getActiveTab();
  const q = document.getElementById('filter-input').value;
  const useRegex = document.getElementById('filter-regex').checked;
  const invert = document.getElementById('filter-invert').checked;
  const pane = document.getElementById('filter-pane');
  const countEl = document.getElementById('filter-count');

  try {
    const rows = filterLines(tab?.content || '', q, { useRegex, invert });
    countEl.textContent = `${rows.length} 行`;
    pane.innerHTML = '';
    const frag = document.createDocumentFragment();
    for (const r of rows.slice(0, 5000)) {
      const div = document.createElement('div');
      div.className = 'filter-line';
      const ln = document.createElement('span');
      ln.className = 'filter-ln';
      ln.textContent = String(r.lineNumber);
      const txt = document.createElement('span');
      txt.textContent = r.text;
      div.appendChild(ln);
      div.appendChild(txt);
      frag.appendChild(div);
    }
    pane.appendChild(frag);
  } catch (err) {
    countEl.textContent = `正则错误: ${err.message}`;
  }
}

function updateStatusBar() {
  const tab = getActiveTab();
  if (!tab) return;
  const text = tab.content || '';
  const lines = text === '' ? 1 : text.split('\n').length;
  document.getElementById('status-counts').textContent = `${lines} 行 · ${text.length} 字符`;

  if (editorView) {
    const sel = editorView.state.selection;
    const head = sel.main.head;
    const line = editorView.state.doc.lineAt(head);
    const col = head - line.from + 1;
    const extra = sel.ranges.length > 1 ? `（${sel.ranges.length} 行多光标）` : '';
    document.getElementById('status-cursor').textContent = `Ln ${line.number}, Col ${col}${extra}`;
  }

  document.getElementById('select-lang').value = tab.language;
  document.getElementById('btn-eol').textContent = tab.eol;
  document.getElementById('select-encoding').value = tab.encoding;
}

function selectTab(id) {
  state.activeId = id;
  const tab = getActiveTab();
  if (tab) {
    mountEditor(tab);
    renderTabs();
    scheduleSessionSave();
  }
}

function openLoadedFile(file) {
  const existing = state.tabs.find((t) => t.filePath && t.filePath === file.filePath);
  if (existing) {
    selectTab(existing.id);
    return;
  }
  const tab = createTab({
    title: file.title,
    filePath: file.filePath,
    content: file.content,
    language: detectLanguageFromFilename(file.title),
    encoding: file.encoding,
    eol: file.eol,
    dirty: false
  });
  if (state.tabs.length === 1 && !state.tabs[0].filePath && state.tabs[0].content === '') {
    state.tabs = [tab];
  } else {
    state.tabs.push(tab);
  }
  selectTab(tab.id);
}

function closeTab(id) {
  const next = closeTabState(state.tabs, state.activeId, id);
  state.tabs = next.tabs;
  state.activeId = next.activeId;
  selectTab(state.activeId);
}

async function saveActive(forceSaveAs = false) {
  const tab = getActiveTab();
  if (!tab || !api) return;
  const saved = await api.saveFile({
    filePath: tab.filePath,
    content: tab.content,
    encoding: tab.encoding,
    eol: tab.eol,
    forceSaveAs,
    defaultName: tab.title.includes('.') ? tab.title : `${tab.title}.txt`
  });
  if (saved) {
    tab.filePath = saved.filePath;
    tab.title = saved.title;
    tab.language = detectLanguageFromFilename(saved.title);
    tab.dirty = false;
    renderTabs();
    editorView?.dispatch({ effects: langCompartment.reconfigure(languageExtension(tab.language)) });
    updateStatusBar();
    scheduleSessionSave();
  }
}

function runAction(action, payload) {
  const tab = getActiveTab();
  if (!tab) return;
  switch (action) {
    case 'new-tab': {
      const fresh = createTab();
      state.tabs.push(fresh);
      selectTab(fresh.id);
      break;
    }
    case 'open-file':
      api?.openFileDialog().then((files) => files.forEach(openLoadedFile));
      break;
    case 'save':
      saveActive(false);
      break;
    case 'save-as':
      saveActive(true);
      break;
    case 'close-tab':
      closeTab(tab.id);
      break;
    case 'line-op':
      if (payload === 'dedupe') replaceEditorContent(deduplicateLines(tab.content));
      if (payload === 'remove-empty') replaceEditorContent(removeEmptyLines(tab.content));
      if (payload === 'sort-asc') replaceEditorContent(sortLines(tab.content, false));
      if (payload === 'sort-desc') replaceEditorContent(sortLines(tab.content, true));
      break;
    case 'format':
      try {
        replaceEditorContent(formatJSON(tab.content, payload === 'json-minify'));
      } catch (err) {
        alert(`JSON 解析失败：${err.message}`);
      }
      break;
    case 'transform':
      try {
        if (payload === 'base64-encode') replaceEditorContent(btoa(unescape(encodeURIComponent(tab.content))));
        if (payload === 'base64-decode') replaceEditorContent(decodeURIComponent(escape(atob(tab.content.trim()))));
        if (payload === 'url-decode') replaceEditorContent(decodeURIComponent(tab.content));
        if (payload === 'timestamp') replaceEditorContent(convertUnixTimestamps(tab.content));
      } catch (err) {
        alert(`转换失败：${err.message}`);
      }
      break;
    case 'toggle-filter':
      state.filterOpen = !state.filterOpen;
      applyWorkspaceLayout();
      if (state.filterOpen) document.getElementById('filter-input').focus();
      break;
    case 'toggle-md-split':
      if (tab.language !== 'markdown') {
        tab.language = 'markdown';
        editorView?.dispatch({ effects: langCompartment.reconfigure(languageExtension('markdown')) });
      }
      state.mdMode = state.mdMode === 'split' ? 'edit' : 'split';
      renderTabs();
      break;
    case 'toggle-wrap':
      state.wordWrap = !state.wordWrap;
      editorView?.dispatch({ effects: wrapCompartment.reconfigure(state.wordWrap ? EditorView.lineWrapping : []) });
      scheduleSessionSave();
      break;
    case 'zoom':
      state.fontSize = Math.min(26, Math.max(10, state.fontSize + payload));
      editorView?.dispatch({ effects: fontCompartment.reconfigure(EditorView.theme({ '&': { fontSize: `${state.fontSize}px` } })) });
      scheduleSessionSave();
      break;
    case 'toggle-theme':
      state.dark = !state.dark;
      document.body.classList.toggle('dark', state.dark);
      scheduleSessionSave();
      break;
    case 'toggle-palette':
      openPalette();
      break;
    case 'open-column-modal':
      document.getElementById('column-backdrop').classList.remove('hidden');
      break;
  }
}

const paletteCommands = [
  { title: '安装桌面右键「新建 TXT 文件」', sub: '写入 HKCU 注册表，桌面空白处右键一键新建 TXT', run: () => api?.installContextMenu() },
  { title: 'Markdown 分屏实时预览', sub: '左侧编辑 + 右侧预览 (Ctrl+Shift+M)', run: () => runAction('toggle-md-split') },
  { title: '实时日志过滤视图', sub: '按关键词/正则实时过滤行 (Ctrl+L)', run: () => runAction('toggle-filter') },
  { title: '列编辑器（前缀 / 后缀 / 编号）', sub: '批量给每行加前缀、后缀或序号 (Alt+C)', run: () => runAction('open-column-modal') },
  { title: '格式化 JSON', sub: '美化缩进 (Ctrl+Shift+J)', run: () => runAction('format', 'json-pretty') },
  { title: '压缩 JSON', sub: '单行压缩 (Ctrl+Alt+J)', run: () => runAction('format', 'json-minify') },
  { title: '去除重复行', sub: '保留首次出现顺序', run: () => runAction('line-op', 'dedupe') },
  { title: '删除空行', sub: '移除空白行', run: () => runAction('line-op', 'remove-empty') },
  { title: '行升序排列 (A→Z)', sub: '字典序升序', run: () => runAction('line-op', 'sort-asc') },
  { title: 'Unix 时间戳转本地时间', sub: '10 位秒 / 13 位毫秒', run: () => runAction('transform', 'timestamp') },
  { title: '切换深色 / 浅色主题', sub: 'Quiet Chrome 深浅色切换', run: () => runAction('toggle-theme') }
];

function openPalette() {
  const backdrop = document.getElementById('palette-backdrop');
  const input = document.getElementById('palette-input');
  backdrop.classList.remove('hidden');
  input.value = '';
  renderPaletteList('');
  input.focus();
}

function renderPaletteList(query) {
  const q = query.trim().toLowerCase();
  const list = document.getElementById('palette-list');
  list.innerHTML = '';
  for (const cmd of paletteCommands.filter((c) => !q || c.title.toLowerCase().includes(q) || c.sub.toLowerCase().includes(q))) {
    const item = document.createElement('div');
    item.className = 'palette-item';
    item.innerHTML = `<span>${cmd.title}</span><span class="palette-sub">${cmd.sub}</span>`;
    item.onclick = () => {
      document.getElementById('palette-backdrop').classList.add('hidden');
      cmd.run();
    };
    list.appendChild(item);
  }
}

async function init() {
  const saved = await api?.loadSession();
  if (saved && Array.isArray(saved.tabs) && saved.tabs.length > 0) {
    state.tabs = saved.tabs;
    state.activeId = saved.activeId || saved.tabs[0].id;
    state.dark = Boolean(saved.dark);
    state.fontSize = saved.fontSize || 14;
    state.wordWrap = Boolean(saved.wordWrap);
  } else {
    const first = createTab({ title: 'new 1' });
    state.tabs = [first];
    state.activeId = first.id;
  }
  document.body.classList.toggle('dark', state.dark);
  selectTab(state.activeId);

  document.getElementById('btn-new-tab').onclick = () => runAction('new-tab');
  document.querySelectorAll('.md-btn').forEach((btn) => {
    btn.onclick = () => {
      state.mdMode = btn.dataset.mdMode;
      applyWorkspaceLayout();
    };
  });

  document.getElementById('select-lang').onchange = (e) => {
    const tab = getActiveTab();
    if (!tab) return;
    tab.language = e.target.value;
    editorView?.dispatch({ effects: langCompartment.reconfigure(languageExtension(tab.language)) });
    renderTabs();
    scheduleSessionSave();
  };

  document.getElementById('btn-eol').onclick = () => {
    const tab = getActiveTab();
    if (!tab) return;
    tab.eol = tab.eol === 'LF' ? 'CRLF' : 'LF';
    tab.dirty = true;
    updateStatusBar();
    renderTabs();
    scheduleSessionSave();
  };

  document.getElementById('select-encoding').onchange = async (e) => {
    const tab = getActiveTab();
    if (!tab) return;
    const enc = e.target.value;
    tab.encoding = enc;
    if (tab.filePath && !tab.dirty && api) {
      const reloaded = await api.readFile(tab.filePath, enc);
      tab.content = reloaded.content;
      replaceEditorContent(tab.content);
      tab.dirty = false;
    }
    updateStatusBar();
    scheduleSessionSave();
  };

  document.getElementById('filter-input').oninput = renderFilterResults;
  document.getElementById('filter-regex').onchange = renderFilterResults;
  document.getElementById('filter-invert').onchange = renderFilterResults;
  document.getElementById('filter-close').onclick = () => {
    state.filterOpen = false;
    applyWorkspaceLayout();
  };
  document.getElementById('filter-extract').onclick = () => {
    const tab = getActiveTab();
    const q = document.getElementById('filter-input').value;
    const useRegex = document.getElementById('filter-regex').checked;
    const invert = document.getElementById('filter-invert').checked;
    const rows = filterLines(tab?.content || '', q, { useRegex, invert });
    const fresh = createTab({ content: rows.map((r) => r.text).join('\n'), dirty: true });
    state.tabs.push(fresh);
    state.filterOpen = false;
    selectTab(fresh.id);
  };

  document.getElementById('palette-input').oninput = (e) => renderPaletteList(e.target.value);
  document.getElementById('palette-backdrop').onclick = (e) => {
    if (e.target.id === 'palette-backdrop') e.target.classList.add('hidden');
  };
  document.getElementById('col-cancel').onclick = () => document.getElementById('column-backdrop').classList.add('hidden');
  document.getElementById('col-apply').onclick = () => {
    const tab = getActiveTab();
    if (!tab) return;
    const mode = document.getElementById('col-mode').value;
    const value = document.getElementById('col-value').value;
    replaceEditorContent(applyColumnInsert(tab.content, { mode, value, separator: value || '. ' }));
    document.getElementById('column-backdrop').classList.add('hidden');
  };

  window.addEventListener('dragover', (e) => e.preventDefault());
  window.addEventListener('drop', async (e) => {
    e.preventDefault();
    for (const f of Array.from(e.dataTransfer?.files || [])) {
      if (f.path && api) {
        openLoadedFile(await api.readFile(f.path));
      }
    }
  });

  api?.onMenuAction(({ action, payload }) => runAction(action, payload));
  api?.onOpenExternalFile((file) => openLoadedFile(file));
}

init();
