// これからの点検だけ、会社名を顧客アプリから取り直す（一覧画面のボタン）
(() => {
  'use strict';

  const CUSTOMER_APP = 74; // 顧客のアプリの番号に変える
  const BUTTON_ID = 'refresh-lookup-button';
  const READ_LIMIT = 500; // 1 回に読める件数の上限
  const WRITE_LIMIT = 100; // 1 回に書ける件数の上限
  const url = kintone.api.url('/k/v1/records.json', true);

  const readAll = async (app, condition, fields) => {
    const all = [];
    let lastId = 0;
    for (;;) {
      const { records } = await kintone.api(url, 'GET', {
        app,
        fields: ['$id', ...fields],
        query: `${condition}$id > ${lastId} order by $id asc limit ${READ_LIMIT}`,
      });
      all.push(...records);
      if (records.length < READ_LIMIT) {
        return all;
      }
      lastId = records[records.length - 1].$id.value;
    }
  };

  // 会社名が古い記録だけを選ぶ
  const findOld = async () => {
    const customers = await readAll(CUSTOMER_APP, '', ['顧客コード', '会社名']);
    const names = new Map(customers.map((c) => [c.顧客コード.value, c.会社名.value]));
    const plans = await readAll(kintone.app.getId(), '状況 in ("予定") and ', ['顧客コード', '会社名']);
    return plans.filter(
      (p) => names.has(p.顧客コード.value) && names.get(p.顧客コード.value) !== p.会社名.value
    );
  };

  // 同じ顧客コードを入れ直すと、写しが取り直される
  const refresh = async (records) => {
    for (let i = 0; i < records.length; i += WRITE_LIMIT) {
      await kintone.api(url, 'PUT', {
        app: kintone.app.getId(),
        records: records.slice(i, i + WRITE_LIMIT).map((r) => ({
          id: r.$id.value,
          record: { 顧客コード: { value: r.顧客コード.value } },
        })),
      });
    }
  };

  const onClick = async (button) => {
    button.disabled = true;
    try {
      const old = await findOld();
      if (old.length === 0) {
        await kintone.showNotification('INFO', '古い会社名はありません。');
      } else if (window.confirm(`${old.length} 件の会社名を取り直します。よろしいですか。`)) {
        await refresh(old);
        location.reload();
      }
    } catch (error) {
      await kintone.showNotification('ERROR', `途中で止まりました。もう一度押してください。${error.message}`);
    }
    button.disabled = false;
  };

  kintone.events.on('app.record.index.show', (event) => {
    const space = kintone.app.getHeaderMenuSpaceElement();
    if (!space || document.getElementById(BUTTON_ID)) {
      return event;
    }
    const button = document.createElement('button');
    button.id = BUTTON_ID;
    button.type = 'button';
    button.textContent = '会社名を取り直す';
    button.addEventListener('click', () => onClick(button));
    space.appendChild(button);
    return event;
  });
})();
