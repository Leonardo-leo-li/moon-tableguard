// Fixed synthetic examples. The fragment never contains user table data.
const storeOptions = { missing: '008', zeros: '7', fixed: '007' };

function storeSample(key) {
  if (!Object.hasOwn(storeOptions, key)) throw Error('Unknown store case');
  const rows = [['京', '007'], ['沪', storeOptions[key]]];
  return {
    rows,
    detail: '门店,货号\n沪,007',
    master: '分店,编号\n' + rows.map(r => r.join(',')).join('\n')
  };
}
