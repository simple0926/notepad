import test from 'node:test';
import assert from 'node:assert/strict';
import iconv from 'iconv-lite';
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
} from '../src/core.mjs';

test('detects languages from file extensions', () => {
  assert.equal(detectLanguageFromFilename('README.md'), 'markdown');
  assert.equal(detectLanguageFromFilename('config.json'), 'json');
  assert.equal(detectLanguageFromFilename('query.sql'), 'sql');
  assert.equal(detectLanguageFromFilename('notes.txt'), 'plaintext');
});

test('closing single empty tab stays new 1 and never increments', () => {
  const initial = [{ id: 'a', title: 'new 9', filePath: null, content: '', dirty: false }];
  const res1 = closeTabState(initial, 'a', 'a');
  assert.equal(res1.tabs.length, 1);
  assert.equal(res1.tabs[0].title, 'new 1');

  const res2 = closeTabState(res1.tabs, res1.activeId, res1.tabs[0].id);
  assert.equal(res2.tabs[0].title, 'new 1');

  assert.equal(nextAvailableNewTitle(['new 1', 'new 3']), 'new 2');
});

test('line operations, JSON formatting, column insert, and timestamp conversion work', () => {
  assert.equal(deduplicateLines('b\na\nb\nc'), 'b\na\nc');
  assert.equal(removeEmptyLines('a\n  \nb\n'), 'a\nb');
  assert.equal(sortLines('c\na\nb', false), 'a\nb\nc');
  assert.equal(formatJSON('{"b":1,"a":2}', true), '{"b":1,"a":2}');
  assert.equal(applyColumnInsert('a\nb', { mode: 'number', start: 1, step: 1, separator: '. ' }), '1. a\n2. b');
  const converted = convertUnixTimestamps('ts=1700000000');
  assert.match(converted, /^ts=2023-11-1[45] \d{2}:\d{2}:\d{2}$/);
});

test('live log filter supports normal, regex, and invert modes', () => {
  const log = 'INFO ok\nERROR db timeout\nWARN slow\nERROR auth failed';
  assert.equal(filterLines(log, 'error').length, 2);
  assert.equal(filterLines(log, '^WARN', { useRegex: true }).length, 1);
  assert.equal(filterLines(log, 'ERROR', { invert: true }).length, 2);
});

test('iconv-lite round-trips GB18030 Chinese text cleanly', () => {
  const sample = '记事本 Windows 跨平台版 · 中文 GBK 编码测试';
  const encoded = iconv.encode(sample, 'gb18030');
  const decoded = iconv.decode(encoded, 'gb18030');
  assert.equal(decoded, sample);
});
