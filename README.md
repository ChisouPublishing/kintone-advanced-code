# kintone-advanced-code

『業務課題から始める Kintone 実践 発展編』のコードです。

| フォルダ | 章 | 内容 |
|---|---|---|
| `kintone/` | 4〜6、16〜18 | 画面を変える JavaScript と CSS |
| `rest/` | 7 | REST API に送る JSON |
| `google/` | 8 | Google フォームから受付を作る Apps Script |
| `salesforce/` | 9、11、13 | Salesforce の Apex、フロー、項目など |
| `relay/` | 12 | Webhook を受けて渡す中継（Python） |
| `apps/` | – | コードを動かしたアプリの設定（JSON）。見比べる用。[説明](apps/README.md) |

## 使う前に

- アプリの番号と項目名は、自分の環境に合わせて変えてください。
- API トークンなどの秘密の値は入れていません。コードにも書かないでください。置き場所は本の第3章で説明しています。
- 中継の試験は、`cd relay && python3 -m unittest test_relay` で動きます。

## タグ

| タグ | 内容 |
|---|---|
| `v1.0.0` | 第4〜13章の最初の版 |
| `v1.1.0` | 第16〜18章を追加 |
| `v1.2.0` | レビューを反映。PC の画面で確かめた版 |
| `v1.3.0-mobile-error` | **不具合の再現用。業務では使わない**。スマートフォンで失敗を知らせる所がエラーになる（#1、#2） |
| `v1.3.1` | 上の不具合を直した版。本に載せているコード |
| `v1.4.0` | アプリの設定（`apps/`）を追加（#7）。コードは `v1.3.1` と同じ |

直した所は、次のコマンドで見られます。

```bash
git diff v1.3.0-mobile-error v1.3.1 -- kintone
```

`v1.3.0-mobile-error` では、`kintone/close-request.js` の `createDialog` と、`kintone/take-charge.js` の `showNotification` が、スマートフォン用の画面で使えません。`v1.3.1` では `window.alert` に分けています。

履歴は、作業中に残した写しから、段階ごとに組み直したものです。確かめたのは PC の Chrome と、iPhone のシミュレーターの Safari です。スマートフォンの実機と Android では確かめていません。`overdue-color.js` と `refresh-lookup.js` は PC の画面だけで動きます。

## 直すときの流れ

Issue を作り、`issue-番号-…` のブランチで直して `dev` へ、まとめて `master` へ出します。PR には、直す前と後の画面を付けます（`docs/evidence/`）。
