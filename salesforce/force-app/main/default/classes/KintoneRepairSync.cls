/** Kintone から修理受付を読み直し、「修理の状況」へ写す */
public without sharing class KintoneRepairSync implements Queueable, Database.AllowsCallouts {
    public static final String APP_ID = '69'; // 修理受付のアプリの番号に変える

    private final Id logId;
    private final String recordId;

    public KintoneRepairSync(Id logId, String recordId) {
        this.logId = logId;
        this.recordId = recordId;
    }

    public void execute(QueueableContext context) {
        String result;
        try {
            result = sync(recordId);
        } catch (Exception e) {
            result = 'NG ' + e.getMessage();
        }
        update as system new KT_WebhookLog__c(Id = logId, Result__c = result.left(255));
    }

    public static String sync(String recordId) {
        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:KT_Kintone/k/v1/record.json?app=' + APP_ID + '&id=' + recordId);
        request.setMethod('GET');
        request.setTimeout(20000);
        HttpResponse response = new Http().send(request);
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());

        if (response.getStatusCode() == 404) {
            delete as system [SELECT Id FROM KT_Repair__c WHERE ReceiptNo__c = :recordId WITH SYSTEM_MODE];
            return 'OK 削除';
        }
        if (response.getStatusCode() != 200) {
            return 'NG ' + response.getStatusCode() + ' ' + body.get('message');
        }

        Map<String, Object> record = (Map<String, Object>) body.get('record');
        Decimal revision = Decimal.valueOf(text(record, '$revision'));
        List<KT_Repair__c> current = [SELECT Revision__c FROM KT_Repair__c WHERE ReceiptNo__c = :recordId WITH SYSTEM_MODE FOR UPDATE];
        if (!current.isEmpty() && current[0].Revision__c >= revision) {
            return 'OK 新しいものが入っている';
        }
        KT_Repair__c repair = toRepair(record);
        Database.upsert(repair, KT_Repair__c.ReceiptNo__c, AccessLevel.SYSTEM_MODE);
        return 'OK ' + repair.Status__c;
    }

    public static KT_Repair__c toRepair(Map<String, Object> record) {
        String recordId = text(record, '$id');
        String dueDate = text(record, '対応期限');
        return new KT_Repair__c(
            ReceiptNo__c = recordId,
            Name = (recordId + ' ' + text(record, '会社名')).left(80),
            Company__c = cut(text(record, '会社名'), 255),
            Status__c = cut(text(record, '状況'), 40),
            Request__c = cut(text(record, '依頼内容'), 5000),
            DueDate__c = String.isBlank(dueDate) ? null : Date.valueOf(dueDate),
            Revision__c = Decimal.valueOf(text(record, '$revision'))
        );
    }

    // 写しの項目より長い文字は、入る分だけにする
    private static String cut(String value, Integer size) {
        return value == null ? null : value.left(size);
    }

    private static String text(Map<String, Object> record, String code) {
        Map<String, Object> field = (Map<String, Object>) record.get(code);
        return field == null ? null : (String) field.get('value');
    }
}
