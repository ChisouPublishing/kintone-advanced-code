// 残りより多い出庫を、保存する前に止める（追加・編集・一覧での編集）
(() => {
  'use strict';

  const LIMIT = 500; // 1 回に読める件数の上限
  const MINUS = ['出庫']; // 残りを減らす区分

  // 同じ部品の記録を、全部読む。500 件ずつ、番号の順に進む
  const readAll = async (app, part) => {
    const all = [];
    let lastId = 0;
    for (;;) {
      const { records } = await kintone.api(kintone.api.url('/k/v1/records.json', true), 'GET', {
        app,
        fields: ['$id', '区分', '数'],
        query: `部品 in ("${part}") and $id > ${lastId} order by $id asc limit ${LIMIT}`,
      });
      all.push(...records);
      if (records.length < LIMIT) {
        return all;
      }
      lastId = records[records.length - 1].$id.value;
    }
  };

  const signed = (record) => Number(record.数.value) * (MINUS.includes(record.区分.value) ? -1 : 1);

  kintone.events.on(
    [
      'app.record.create.submit',
      'app.record.edit.submit',
      'app.record.index.edit.submit',
      'mobile.app.record.create.submit',
      'mobile.app.record.edit.submit',
    ],
    async (event) => {
      const { record } = event;
      if (!record.部品.value || !record.数.value) {
        return event; // 空は、必須の設定が止める
      }
      try {
        const records = await readAll(event.appId, record.部品.value);
        const others = records.filter((r) => r.$id.value !== String(event.recordId));
        const rest = others.reduce((sum, r) => sum + signed(r), 0);
        const before = records.reduce((sum, r) => sum + signed(r), 0); // 保存する前の残り
        const after = rest + signed(record); // 保存した後の残り
        if (after < 0 && after < before) {
          record.数.error = `残りは ${rest} 個です。数を確かめてください。`;
        }
      } catch (error) {
        event.error = `保存していません。残りを確かめられませんでした。${error.message}`;
      }
      return event;
    }
  );
})();
