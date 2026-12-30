// Apply an optional synthetic example once. Never replace a table on hash changes.
(() => {
  const match = /^#(missing|zeros|fixed)-(store|sku)$/.exec(globalThis.location?.hash || '');
  const link = document.getElementById('compareStore');
  if (!match) return;
  const [, key, mode] = match;
  const data = storeSample(key);
  const scope = mode === 'store' ? ['门店', '分店'] : ['', ''];
  const values = [data.detail, '货号', 'csv', data.master, '编号', 'csv', ...scope];
  entries.forEach((name, index) => { byId(name).value = values[index]; });
  link.href = './index.html#' + key;
  run();
})();
