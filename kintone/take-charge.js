// 詳細画面に「担当を引き受ける」ボタンを出す
(() => {
  'use strict';

  const BUTTON_ID = 'take-charge-button';

  // 担当者を自分に、状況を「対応中」にする
  const takeCharge = (appId, record) =>
    kintone.api(kintone.api.url('/k/v1/record.json', true), 'PUT', {
      app: appId,
      id: record.$id.value,
      revision: record.$revision.value, // 開いた後にほかの人が直していたら、上書きしない
      record: {
        担当者: { value: [{ code: kintone.getLoginUser().code }] },
        状況: { value: '対応中' },
      },
    });

  kintone.events.on(['app.record.detail.show', 'mobile.app.record.detail.show'], (event) => {
    const record = event.record;
    const isMobile = event.type.startsWith('mobile.');
    const space = isMobile
      ? kintone.mobile.app.getHeaderSpaceElement()
      : kintone.app.record.getHeaderMenuSpaceElement();
    const waiting = record.状況.value === '未対応' && record.担当者.value.length === 0;

    document.getElementById(BUTTON_ID)?.remove(); // 2 つ並ぶのを防ぐ
    if (!space || !waiting) {
      return event;
    }

    const button = document.createElement('button');
    button.id = BUTTON_ID;
    button.type = 'button';
    button.className = 'take-charge';
    button.textContent = '担当を引き受ける';
    button.addEventListener('click', async () => {
      button.disabled = true; // 続けて押されるのを防ぐ
      try {
        await takeCharge(event.appId, record);
        location.reload();
      } catch (error) {
        const message =
          error.code === 'GAIA_CO02'
            ? 'ほかの人が先に直しました。画面を開き直して確かめてください。'
            : `引き受けられませんでした。${error.message}`;
        if (isMobile) {
          window.alert(message); // スマートフォンでは showNotification が使えない
        } else {
          await kintone.showNotification('ERROR', message);
        }
        button.disabled = false;
      }
    });
    space.appendChild(button);
    return event;
  });
})();
