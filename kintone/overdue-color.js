// 期限切れで、まだ終わっていない受付を目立たせる（一覧画面）
(() => {
  'use strict';

  // 今日の日付を「2027-01-15」の形で返す
  const today = () => {
    const d = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  };

  // 期限切れ、かつ、完了ではない
  const isOverdue = (record, now) => {
    const due = record.対応期限.value;
    return Boolean(due) && due < now && record.状況.value !== '完了';
  };

  const mark = (column) => ({
    column,
    content: { color: '#b3261e', fontWeight: 'bold' },
    background: { backgroundColor: '#fde7e5' },
  });

  // 期限切れの行に色を付け、ほかの行は元の見た目に戻す
  const paint = async (records) => {
    const now = today();
    const body = records.map((record) => ({
      recordId: record.$id.value,
      style: isOverdue(record, now) ? [mark('対応期限'), mark('状況')] : 'DEFAULT',
    }));
    if (body.length > 0) {
      await kintone.app.setRecordListStyle({ body });
    }
  };

  // 一覧を開いたとき。表の形の一覧だけを対象にする
  kintone.events.on('app.record.index.show', async (event) => {
    if (event.viewType === 'list') {
      await paint(event.records);
    }
    return event;
  });

  // 一覧の上で直した後。直した行の色を、付け直すか、消す
  kintone.events.on('app.record.index.edit.finish', async (event) => {
    await paint([event.record]);
    return event;
  });
})();
