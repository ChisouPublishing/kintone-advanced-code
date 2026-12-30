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

  kintone.events.on('app.record.index.show', async (event) => {
    if (event.viewType !== 'list') {
      return event; // 表の形の一覧だけを対象にする
    }
    const now = today();
    const body = event.records
      .filter((record) => isOverdue(record, now))
      .map((record) => ({
        recordId: record.$id.value,
        style: [mark('対応期限'), mark('状況')],
      }));
    await kintone.app.setRecordListStyle({ body });
    return event;
  });
})();
