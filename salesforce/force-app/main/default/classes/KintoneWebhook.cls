/** Kintone の Webhook を受ける。本文は信用せず、記録の番号だけを使う */
@RestResource(urlMapping='/kintone/webhook')
global without sharing class KintoneWebhook {
    @HttpPost
    global static void receive() {
        RestRequest request = RestContext.request;
        RestContext.response.statusCode = 200;

        KT_WebhookLog__c log = new KT_WebhookLog__c(
            Headers__c = headerNames(request),
            Body__c = request.requestBody == null ? '' : request.requestBody.toString().left(131072)
        );
        try {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(log.Body__c);
            Map<String, Object> app = (Map<String, Object>) body.get('app');
            log.EventId__c = (String) body.get('id');
            log.EventType__c = (String) body.get('type');
            log.AppId__c = (String) app.get('id');
            log.RecordId__c = recordId(body);
        } catch (Exception e) {
            RestContext.response.statusCode = 400;
            return; // 形の違うものは、記録も残さない
        }
        if (log.AppId__c != KintoneRepairSync.APP_ID || log.EventId__c == null || log.RecordId__c == null || !log.RecordId__c.isNumeric()) {
            RestContext.response.statusCode = 400;
            return;
        }

        // 同じ知らせが 2 度届いたら、1 度目だけを扱う
        Database.SaveResult saved = Database.insert(log, false, AccessLevel.SYSTEM_MODE);
        if (saved.isSuccess()) {
            System.enqueueJob(new KintoneRepairSync(log.Id, log.RecordId__c));
        } else if (saved.getErrors()[0].getStatusCode() != StatusCode.DUPLICATE_VALUE) {
            RestContext.response.statusCode = 500; // 記録できなかった。Kintone のログに失敗と出す
        }
    }

    // 削除とコメントは recordId に、ほかは record の $id に番号が入る
    private static String recordId(Map<String, Object> body) {
        if (body.containsKey('recordId')) {
            return String.valueOf(body.get('recordId'));
        }
        Map<String, Object> record = (Map<String, Object>) body.get('record');
        return (String) ((Map<String, Object>) record.get('$id')).get('value');
    }

    private static String headerNames(RestRequest request) {
        List<String> lines = new List<String>();
        for (String name : request.headers.keySet()) {
            lines.add(name + ': ' + request.headers.get(name));
        }
        lines.sort();
        return String.join(lines, '\n').left(10000);
    }
}
