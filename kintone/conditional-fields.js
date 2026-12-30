// 「次回に続く」のときだけ、次回の予定日と続く理由を出す（追加・編集・詳細画面）
(() => {
  'use strict';

  const SWITCH = '作業の結果';
  const SHOW_WHEN = '次回に続く';
  const TARGETS = ['次回の予定日', '続く理由'];

  const isContinued = (record) => record[SWITCH].value === SHOW_WHEN;

  // 画面を開いたときと、選び直したとき
  kintone.events.on(
    [
      'app.record.create.show',
      'app.record.edit.show',
      'app.record.detail.show',
      `app.record.create.change.${SWITCH}`,
      `app.record.edit.change.${SWITCH}`,
      'mobile.app.record.create.show',
      'mobile.app.record.edit.show',
      'mobile.app.record.detail.show',
      `mobile.app.record.create.change.${SWITCH}`,
      `mobile.app.record.edit.change.${SWITCH}`,
    ],
    (event) => {
      const app = event.type.startsWith('mobile.') ? kintone.mobile.app : kintone.app;
      for (const code of TARGETS) {
        app.record.setFieldShown(code, isContinued(event.record));
      }
      return event;
    }
  );

  // 保存の前。出ている項目は空を止め、隠れている項目は空にする
  kintone.events.on(
    [
      'app.record.create.submit',
      'app.record.edit.submit',
      'app.record.index.edit.submit',
      'mobile.app.record.create.submit',
      'mobile.app.record.edit.submit',
    ],
    (event) => {
      for (const code of TARGETS) {
        const field = event.record[code];
        if (!isContinued(event.record)) {
          field.value = null;
        } else if (!field.value) {
          field.error = '次回に続くときは、入れてください。';
          event.error = '保存していません。次回に続くときは、予定日と理由を入れてください。';
        }
      }
      return event;
    }
  );
})();
