import test from 'node:test';
import assert from 'node:assert/strict';
import { designData, fields, patch, imagePatch } from '../src/easy-fields.js';
test('saved Fabric strings and fixed transforms survive native field edits', () => {
  const before = designData({ front: { object: JSON.stringify({ objects: [
    { type: 'group', left: 42, objects: [{ id: 'name', type: 'i-text', text: '你好', angle: 13,
      customConfig: { maxCount: 20, syncKey: 'name' } }] },
  ] }) }, back: { objects: [{ id: 'other', type: 'text', text: '你好', customConfig: { syncKey: 'name' } }] } });
  const allowed = fields(before);
  assert.equal(allowed.length, 1);
  const changed = patch(before, allowed[0], { text: '世界 🌏' });
  assert.equal(changed.front.objects[0].left, 42);
  assert.equal(changed.front.objects[0].objects[0].angle, 13);
  assert.equal(changed.back.objects[0].text, '世界 🌏');
  assert.equal(before.back.objects[0].text, '你好');
});
test('explicit empty object arrays are authoritative, malformed states fail closed', () => {
  assert.deepEqual(designData({ front: { objects: [], object: '{"objects":[{"id":"hidden"}]}' } }).front.objects, []);
  assert.throws(() => designData({ front: [] }));
});
test('image replacement preserves the printed box and mirrored direction', () => {
  const result = imagePatch({ width: 100, height: 200, scaleX: -2, scaleY: 2 }, '/image', 800, 800);
  assert.equal(result.width * Math.abs(result.scaleX), 200);
  assert.equal(result.height * Math.abs(result.scaleY), 400);
  assert.equal(result.scaleX < 0, true);
  assert.equal(result.originSrc, '/image');
  assert.throws(() => imagePatch({}, '/image', 0, 0));
});
