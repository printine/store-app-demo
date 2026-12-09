// The store validates saved customConfig against the frozen approved document.
// Keep group geometry and non-editable properties verbatim when updating fields.
export const record = value => value !== null && typeof value === 'object' && !Array.isArray(value);
export function designData(value) {
  if (!record(value)) throw new Error('invalidResponse');
  return Object.fromEntries(Object.entries(value).map(([id, raw]) => {
    if (!record(raw)) throw new Error('invalidResponse');
    const state = !Array.isArray(raw.objects) && typeof raw.object === 'string'
      ? { ...raw, ...JSON.parse(raw.object) } : raw;
    if (!Array.isArray(state.objects)) throw new Error('invalidResponse');
    const result = { ...state }; delete result.object;
    return [id, result];
  }));
}
export function objects(nodes) {
  return Array.isArray(nodes) ? nodes.filter(record).flatMap(node => [node, ...objects(node.objects)]) : [];
}
export function fields(data) {
  const result = [], synced = new Set();
  for (const [area, state] of Object.entries(data)) for (const object of objects(state.objects)) {
    const config = object.customConfig;
    if (typeof object.id !== 'string' || !record(config)) continue;
    const type = object.type === 'image' ? 'image' : String(object.type).toLowerCase().includes('text') ? 'text' : null;
    if (!type || config.syncKey && synced.has(String(config.syncKey))) continue;
    if (config.syncKey) synced.add(String(config.syncKey));
    const options = Array.isArray(config.options) ? config.options.filter(record) : [];
    const choices = type === 'text'
      ? [...new Set([object.text, ...options.map(option => option.value)].filter(value => typeof value === 'string'))]
        .map(value => ({ label: value, value }))
      : options.map((option, index) => ({ label: String(option.label || option.name || index + 1), value: option.value, ...option }));
    const fonts = config.enableOptionalFont === true && Array.isArray(config.optionalFontList)
      ? config.optionalFontList.flatMap(font => (font.files || []).map(file => ({
        label: `${font.family} ${file.weight || ''} ${file.style || ''}`.trim(),
        patch: { fontFamily: font.family, fontWeight: file.weight, fontStyle: file.style, fontPath: file.url || '' },
      }))) : [];
    result.push({ id: object.id, area, type, label: String(config.name || object.name || 'Personalize'),
      description: String(config.description || ''), hint: String(config.hintText || ''),
      fontFamily: String(object.fontFamily || ''), fontWeight: object.fontWeight ?? 400,
      fontStyle: object.fontStyle || 'normal', fontPath: object.fontPath || '',
      fill: typeof object.fill === 'string' ? object.fill : '#000000',
      showCount: Number(config.maxCount) > 0,
      value: type === 'text' ? String(object.text || '') : String(object.src || ''),
      maxLength: Number(config.maxCount) > 0 ? Math.max(1, Math.floor(Math.min(500, Number(config.maxCount)))) : 500,
      choices: options.length ? choices : [], fonts, color: config.enableColor === true || object.sourceType === 'svg',
      config, object });
  }
  if (result.length > 100 || new Set(result.map(field => field.id)).size !== result.length) throw new Error('invalidResponse');
  return result;
}
export function patch(data, field, changes) {
  const apply = (nodes, area) => nodes.map(node => {
    if (!record(node)) return node;
    const match = area === field.area && node.id === field.id ||
      field.config.syncKey && node.customConfig?.syncKey === field.config.syncKey;
    return match ? { ...node, ...changes }
      : Array.isArray(node.objects) ? { ...node, objects: apply(node.objects, area) } : node;
  });
  return Object.fromEntries(Object.entries(data).map(([area, state]) => [area, { ...state, objects: apply(state.objects, area) }]));
}
export function imagePatch(object, src, width, height) {
  const boxWidth = Number(object.width) * Math.abs(Number(object.scaleX ?? 1));
  const boxHeight = Number(object.height) * Math.abs(Number(object.scaleY ?? 1));
  if (![width, height, boxWidth, boxHeight].every(n => Number.isFinite(n) && n > 0)) throw new Error('invalidResponse');
  const scale = Math.max(boxWidth / width, boxHeight / height);
  return { src, originSrc: src, fullSizeSrc: src, width: boxWidth / scale, height: boxHeight / scale,
    scaleX: scale * Math.sign(Number(object.scaleX ?? 1)), scaleY: scale * Math.sign(Number(object.scaleY ?? 1)),
    cropX: (width - boxWidth / scale) / 2, cropY: (height - boxHeight / scale) / 2 };
}
