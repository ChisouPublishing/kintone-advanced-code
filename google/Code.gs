/**
 * Google フォームの回答を、Kintone の「Webからの依頼」へ登録する
 * 次の行は、許可の範囲を「このフォームだけ」に狭める
 * @OnlyCurrentDoc
 */

const APP_ID = 70; // 自分のアプリの番号に変える

// フォームの質問の名前と、Kintone のフィールドコードをそろえておく
const FIELDS = ['お客様の会社名', 'お名前', '電話番号', '設備の場所', '依頼内容'];

// トリガーから呼ばれる。回答が 1 件届くたびに動く
function onFormSubmit(e) {
  send_(e.response);
}

// 届いていない回答を入れ直す。手で実行するか、1 日 1 回動かす
function resendRecent() {
  const from = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000); // 7 日前から
  const counts = { 登録した: 0, 登録済み: 0, 失敗: 0 };
  FormApp.getActiveForm()
    .getResponses(from)
    .forEach((response) => {
      try {
        counts[send_(response)] += 1;
      } catch (error) {
        counts.失敗 += 1; // 1 件が断られても、残りは続ける
        console.error(error.message);
      }
    });
  console.log(JSON.stringify(counts));
  if (counts.失敗 > 0) {
    throw new Error(`${counts.失敗} 件を登録できませんでした。`); // 失敗の知らせを届けるため
  }
}

// 1 件の回答を登録する
function send_(response) {
  const record = {
    回答番号: { value: answerKey_(response) },
    受付日時: {
      value: Utilities.formatDate(response.getTimestamp(), 'UTC', "yyyy-MM-dd'T'HH:mm:ss'Z'"),
    },
  };
  response.getItemResponses().forEach((item) => {
    const title = item.getItem().getTitle();
    if (FIELDS.includes(title)) {
      record[title] = { value: item.getResponse() };
    }
  });

  const settings = PropertiesService.getScriptProperties();
  const answer = UrlFetchApp.fetch(`${settings.getProperty('KINTONE_URL')}/k/v1/record.json`, {
    method: 'post',
    contentType: 'application/json',
    headers: { 'X-Cybozu-API-Token': settings.getProperty('KINTONE_TOKEN') },
    payload: JSON.stringify({ app: APP_ID, record }),
    muteHttpExceptions: true, // 断られた理由を読むため
  });

  if (answer.getResponseCode() === 200) {
    return '登録した';
  }
  const text = answer.getContentText();
  if (isDuplicate_(text)) {
    return '登録済み'; // 同じ回答は 2 度入れない
  }
  throw new Error(`Kintone に登録できませんでした。${answer.getResponseCode()} ${text}`);
}

// 断られた理由が、回答番号の重複かどうか
function isDuplicate_(text) {
  try {
    const messages = JSON.parse(text).errors?.['record.回答番号.value']?.messages || [];
    return messages.some((m) => m.includes('重複'));
  } catch (error) {
    return false; // 混み合っているときなど、JSON ではない答えもある
  }
}

// 回答ごとに変わらない番号を作る。回答の ID は長く、重複を禁止した項目（64 文字まで）に入らないので縮める
function answerKey_(response) {
  return Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, response.getId())
    .map((byte) => (byte & 0xff).toString(16).padStart(2, '0'))
    .join('');
}
