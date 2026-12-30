// 受付番号が入った状態で開いたら、「取得」を代わりに押す（追加画面）
(() => {
  'use strict';

  const LOOKUP = '受付番号';

  kintone.events.on(['app.record.create.show', 'mobile.app.record.create.show'], (event) => {
    const field = event.record[LOOKUP];
    if (field.value) {
      field.lookup = true;
    }
    return event;
  });
})();
