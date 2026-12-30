// 日付の前後と担当の抜けを、保存する前に止める（追加・編集・一覧での編集）
(() => {
  'use strict';

  // 間違いの一覧を返す。1 つも無ければ空の配列
  const findMistakes = (record) => {
    const received = record.受付日.value;
    const due = record.対応期限.value;
    const visit = record.作業予定日.value;
    const mistakes = [];

    if (received && due && due < received) {
      mistakes.push(['対応期限', '受付日より前の日付です。年と月を確かめてください。']);
    }
    if (received && visit && visit < received) {
      mistakes.push(['作業予定日', '受付日より前の日付です。年と月を確かめてください。']);
    }
    if (record.状況.value !== '未対応' && record.担当者.value.length === 0) {
      mistakes.push(['担当者', '状況を進めるときは、担当者を選んでください。']);
    }
    return mistakes;
  };

  const events = [
    'app.record.create.submit',
    'app.record.edit.submit',
    'app.record.index.edit.submit',
    'mobile.app.record.create.submit',
    'mobile.app.record.edit.submit',
  ];

  kintone.events.on(events, (event) => {
    const mistakes = findMistakes(event.record);
    for (const [field, message] of mistakes) {
      event.record[field].error = message; // 項目の下に出る
    }
    if (mistakes.length > 0) {
      event.error = `保存していません。${mistakes.map(([field]) => field).join('、')}を直してください。`;
    }
    return event; // 必ず返す
  });
})();
