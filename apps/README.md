# アプリの設定（JSON）

本で作った8つのアプリの設定を、Kintone の REST API で読み取ったものです。自分のアプリと、フィールドコードや選択肢を見比べるために使います。

フォルダ名の先頭の数字は、試した環境でのアプリの番号です。番号は環境ごとに変わります。

| フォルダ | 適用しているコード（`kintone/`） | 参照するアプリ |
|---|---|---|
| `69_修理受付` | `overdue-color.js`、`take-charge.js`・`.css`、`check-before-save.js` | 7（ルックアップ）、73（アクション） |
| `70_Webからの依頼` | なし | 7（ルックアップ）、69（アクション） |
| `71_案件` | なし | 7（ルックアップ） |
| `73_作業報告` | `conditional-fields.js`、`auto-lookup.js`、`close-request.js` | 69（ルックアップ） |
| `74_顧客` | なし | なし |
| `75_車の予約` | `no-double-booking.js` | なし |
| `76_部品の入出庫` | `stock-check.js` | なし |
| `77_点検の予定` | `refresh-lookup.js` | 74（ルックアップ） |

7番は「顧客」です。前の本『業務課題から始める Kintone 実践』で作ったアプリなので、ここには入れていません。

## ファイルと API

どれも `GET /k/v1/….json?app=番号` で読み取れます。

| ファイル | API | 内容 |
|---|---|---|
| `settings.json` | `app/settings` | アプリ名、説明など |
| `fields.json` | `app/form/fields` | フィールド |
| `layout.json` | `app/form/layout` | フォームの配置 |
| `views.json` | `app/views` | 一覧 |
| `customize.json` | `app/customize` | 適用している JavaScript と CSS |
| `actions.json` | `app/actions` | アクション |
| `acl.json` | `app/acl` | アプリのアクセス権 |
| `notifications-general.json` | `app/notifications/general` | アプリの条件通知 |

次の設定も読み取りましたが、どのアプリでも使っていないので、ファイルはありません：プロセス管理、レコードとフィールドのアクセス権、グラフ、レコードの条件通知、リマインダー、プラグイン。

## 知っておくこと

- **そのまま送り返すためのファイルではありません。** 設定の版の番号（`revision`）、ファイルキー、一覧などの内部番号を除いています。この JSON からアプリを作る操作は試していません。
- `customize.json` の `scope` が `ADMIN` なのは、試す間、適用の範囲を管理者だけにしていたためです。
- Webhook と API トークンの設定は入っていません。環境ごとに作ります。
- 自分の設定を公開の場所に置くときは、アクセス権や通知にログイン名が入っていないかを先に見てください。
