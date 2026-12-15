import {test} from 'node:test';
import assert from 'node:assert/strict';
import {beijingDay,announcementLines} from '../site-announcement.mjs';
import {injectNotice} from '../scripts/stage-site-announcement.mjs';
test('Beijing daily boundary', () => {
  assert.equal(beijingDay(new Date('2026-12-15T15:59:59Z')), '2026-12-15');
  assert.equal(beijingDay(new Date('2026-12-15T16:00:00Z')), '2026-12-16');
});
test('approved copy uses June 30 and does not mention Tongcoins', () => {
  assert.equal(announcementLines[0], '本站不收费，部分功能需要登录。');
  assert.match(announcementLines[2], /6 月 30 日.*永久会员/);
  assert.doesNotMatch(announcementLines.join(''), /潼币/);
});
test('deep page injection uses same-origin external assets and is idempotent', () => {
  for (const html of ['<html><head></head><body></body></html>', '<html><body></body></html>', '<p>legacy']) {
    const output = injectNotice(html);
    assert.match(output, /src="\/site-announcement.mjs\?v=1"/);
    assert.match(output, /href="\/site-announcement.css\?v=1"/);
    assert.equal(injectNotice(output), output);
  }
});
