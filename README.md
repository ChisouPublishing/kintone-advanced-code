# kintone-advanced-code

『業務課題から始める Kintone 実践 発展編』のコードです。

| フォルダ | 章 | 内容 |
|---|---|---|
| `kintone/` | 4〜6、16〜18 | 画面を変える JavaScript と CSS |
| `rest/` | 7 | REST API に送る JSON |
| `google/` | 8 | Google フォームから受付を作る Apps Script |
| `salesforce/` | 9、11、13 | Salesforce の Apex、フロー、項目など |
| `relay/` | 12 | Webhook を受けて渡す中継（Python） |

## 使う前に

- アプリの番号と項目名は、自分の環境に合わせて変えてください。
- API トークンなどの秘密の値は入れていません。コードにも書かないでください。置き場所は本の第3章で説明しています。
- 中継の試験は、`cd relay && python3 -m unittest test_relay` で動きます。
