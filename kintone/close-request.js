// 作業報告が「確認済み」で「終わった」なら、元の受付を「完了」にする（保存の後）
(() => {
  'use strict';

  const REQUEST_APP = 69; // 修理受付のアプリの番号に変える

  const closeRequest = async (id) => {
    const url = kintone.api.url('/k/v1/record.json', true);
    const { record } = await kintone.api(url, 'GET', { app: REQUEST_APP, id });
    if (record.状況.value === '完了') {
      return; // もう完了なら、何もしない
    }
    if (record.担当者.value.length === 0) {
      throw new Error('受付の担当者が空です。先に担当者を入れてください。');
    }
    await kintone.api(url, 'PUT', {
      app: REQUEST_APP,
      id,
      revision: record.$revision.value,
      record: { 状況: { value: '完了' } },
    });
  };

  // 小窓で知らせ、「OK」が押されるまで待つ。スマートフォンでは createDialog が使えない
  const tell = async (message, isMobile) => {
    if (isMobile) {
      window.alert(message);
      return;
    }
    const body = document.createElement('p');
    body.textContent = message;
    body.style.margin = '16px 24px';
    const dialog = await kintone.createDialog({
      title: '受付を確かめてください',
      body,
      showCancelButton: false,
      showCloseButton: false,
    });
    await dialog.show();
  };

  kintone.events.on(
    [
      'app.record.create.submit.success',
      'app.record.edit.submit.success',
      'app.record.index.edit.submit.success',
      'mobile.app.record.create.submit.success',
      'mobile.app.record.edit.submit.success',
    ],
    async (event) => {
      const { record } = event;
      if (record.確認.value !== '確認済み' || record.作業の結果.value !== '終わった') {
        return event;
      }
      try {
        await closeRequest(record.受付番号.value);
      } catch (error) {
        await tell(
          `報告は保存しました。受付 ${record.受付番号.value} は完了にできませんでした。${error.message}`,
          event.type.startsWith('mobile.')
        );
      }
      return event;
    }
  );
})();
