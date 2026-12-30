// 同じ車の、時間が重なる予約を、保存する前に止める（追加・編集・一覧での編集）
(() => {
  'use strict';

  // 時間が重なる予約を探す。今開いている記録は除く
  const findOverlap = async (app, record, recordId) => {
    const query = [
      `使うもの in ("${record.使うもの.value}")`,
      `開始 < "${record.終了.value}"`,
      `終了 > "${record.開始.value}"`,
    ];
    if (recordId) {
      query.push(`$id != "${recordId}"`);
    }
    const { records } = await kintone.api(kintone.api.url('/k/v1/records.json', true), 'GET', {
      app,
      query: `${query.join(' and ')} order by 開始 asc limit 1`,
    });
    return records[0];
  };

  const toText = (value) =>
    new Date(value).toLocaleString('ja-JP', { dateStyle: 'short', timeStyle: 'short' });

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
      if (!record.使うもの.value || !record.開始.value || !record.終了.value) {
        return event; // 空は、必須の設定が止める
      }
      if (record.終了.value <= record.開始.value) {
        record.終了.error = '開始より後の時刻にしてください。';
        return event;
      }
      try {
        const other = await findOverlap(event.appId, record, event.recordId);
        if (other) {
          event.error =
            `保存していません。${other.使う人.value}さんの予約と重なっています` +
            `（${toText(other.開始.value)}〜${toText(other.終了.value)}）。`;
        }
      } catch (error) {
        event.error = `保存していません。ほかの予約を確かめられませんでした。${error.message}`;
      }
      return event;
    }
  );
})();
