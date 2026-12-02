// Shared pure-JS core engines for Notepad Windows (unit-tested with node:test)

export function detectLanguageFromFilename(filename = '') {
  const lower = filename.toLowerCase();
  if (lower.endsWith('.md') || lower.endsWith('.markdown')) return 'markdown';
  if (lower.endsWith('.json')) return 'json';
  if (lower.endsWith('.xml') || lower.endsWith('.html') || lower.endsWith('.plist') || lower.endsWith('.svg')) return 'xml';
  if (lower.endsWith('.sql')) return 'sql';
  if (lower.endsWith('.py')) return 'python';
  if (lower.endsWith('.js') || lower.endsWith('.mjs') || lower.endsWith('.cjs') || lower.endsWith('.ts') || lower.endsWith('.tsx')) return 'javascript';
  if (lower.endsWith('.log')) return 'log';
  return 'plaintext';
}

export function nextAvailableNewTitle(existingTitles = []) {
  const set = new Set(existingTitles);
  let n = 1;
  while (set.has(`new ${n}`)) n += 1;
  return `new ${n}`;
}

export function closeTabState(tabs, activeId, closeId) {
  const idx = tabs.findIndex((t) => t.id === closeId);
  if (idx === -1) return { tabs, activeId };
  const target = tabs[idx];
  if (tabs.length === 1 && !target.filePath && target.content === '') {
    const normalized = { ...target, title: 'new 1', dirty: false };
    return { tabs: [normalized], activeId: normalized.id };
  }
  const remaining = tabs.filter((t) => t.id !== closeId);
  if (remaining.length === 0) {
    const fresh = {
      id: `tab-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
      title: 'new 1',
      filePath: null,
      content: '',
      language: 'plaintext',
      encoding: 'utf-8',
      eol: 'LF',
      dirty: false
    };
    return { tabs: [fresh], activeId: fresh.id };
  }
  const nextActive = activeId === closeId ? remaining[Math.max(0, idx - 1)].id : activeId;
  return { tabs: remaining, activeId: nextActive };
}

export function deduplicateLines(text) {
  const seen = new Set();
  const out = [];
  for (const line of text.split('\n')) {
    if (!seen.has(line)) {
      seen.add(line);
      out.push(line);
    }
  }
  return out.join('\n');
}

export function removeEmptyLines(text) {
  return text.split('\n').filter((l) => l.trim().length > 0).join('\n');
}

export function sortLines(text, descending = false) {
  const lines = text.split('\n');
  lines.sort((a, b) => (descending ? b.localeCompare(a) : a.localeCompare(b)));
  return lines.join('\n');
}

export function formatJSON(text, minify = false) {
  const parsed = JSON.parse(text);
  return minify ? JSON.stringify(parsed) : JSON.stringify(parsed, null, 2);
}

export function filterLines(text, query, { matchCase = false, useRegex = false, invert = false } = {}) {
  const lines = text === '' ? [] : text.split('\n');
  if (!query) {
    return lines.map((line, i) => ({ lineNumber: i + 1, text: line }));
  }
  const flags = matchCase ? '' : 'i';
  const pattern = useRegex ? query : query.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const regex = new RegExp(pattern, flags);
  const res = [];
  for (let i = 0; i < lines.length; i++) {
    const matched = regex.test(lines[i]);
    if (matched !== invert) {
      res.push({ lineNumber: i + 1, text: lines[i] });
    }
  }
  return res;
}

export function applyColumnInsert(text, { mode = 'prefix', value = '', start = 1, step = 1, separator = '. ' } = {}) {
  const lines = text.split('\n');
  if (mode === 'prefix') return lines.map((l) => value + l).join('\n');
  if (mode === 'suffix') return lines.map((l) => l + value).join('\n');
  let cur = start;
  return lines.map((l) => {
    const out = `${cur}${separator}${l}`;
    cur += step;
    return out;
  }).join('\n');
}

export function convertUnixTimestamps(text) {
  return text.replace(/\b(\d{10}|\d{13})\b/g, (m) => {
    const ms = m.length === 13 ? Number(m) : Number(m) * 1000;
    const d = new Date(ms);
    if (Number.isNaN(d.getTime())) return m;
    const pad = (n) => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  });
}
