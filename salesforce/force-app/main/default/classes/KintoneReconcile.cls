/** Kintone と「修理の状況」を突き合わせ、足りないもの・古いもの・消えたものを直す */
public with sharing class KintoneReconcile implements Queueable, Database.AllowsCallouts {
    private static final Integer PAGE = 500; // Kintone が一度に返せる件数の上限
    private final Integer lastId;

    public KintoneReconcile() {
        this(0);
    }

    private KintoneReconcile(Integer lastId) {
        this.lastId = lastId;
    }

    public void execute(QueueableContext context) {
        Integer nextId = run(lastId);
        if (nextId != null) {
            System.enqueueJob(new KintoneReconcile(nextId)); // 続きは次の仕事で読む
        }
    }

    // lastId より後の 1 ページを直す。続きがあれば、最後の番号を返す
    @TestVisible
    private static Integer run(Integer lastId) {
        String query = '$id > ' + lastId + ' order by $id asc limit ' + PAGE;
        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:KT_Kintone/k/v1/records.json?app=' + KintoneRepairSync.APP_ID +
            '&query=' + EncodingUtil.urlEncode(query, 'UTF-8'));
        request.setMethod('GET');
        request.setTimeout(60000);
        HttpResponse response = new Http().send(request);
        if (response.getStatusCode() != 200) {
            throw new CalloutException('Kintone から読めませんでした。' + response.getBody().left(200));
        }

        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
        Map<String, KT_Repair__c> fromKintone = new Map<String, KT_Repair__c>();
        for (Object item : (List<Object>) body.get('records')) {
            KT_Repair__c repair = KintoneRepairSync.toRepair((Map<String, Object>) item);
            fromKintone.put(repair.ReceiptNo__c, repair);
        }
        Integer lastRead = fromKintone.isEmpty() ? lastId : Integer.valueOf(new List<String>(fromKintone.keySet()).get(fromKintone.size() - 1));
        Boolean hasNext = fromKintone.size() == PAGE;

        List<KT_Repair__c> changed = new List<KT_Repair__c>(), gone = new List<KT_Repair__c>();
        Map<String, Decimal> revisions = new Map<String, Decimal>();
        for (KT_Repair__c here : [SELECT ReceiptNo__c, Revision__c FROM KT_Repair__c]) {
            Integer no = Integer.valueOf(here.ReceiptNo__c);
            revisions.put(here.ReceiptNo__c, here.Revision__c);
            if (no > lastId && (!hasNext || no <= lastRead) && !fromKintone.containsKey(here.ReceiptNo__c)) {
                gone.add(here);
            }
        }
        for (KT_Repair__c repair : fromKintone.values()) {
            if (revisions.get(repair.ReceiptNo__c) != repair.Revision__c) {
                changed.add(repair);
            }
        }
        Database.upsert(changed, KT_Repair__c.ReceiptNo__c, AccessLevel.USER_MODE);
        delete as user gone;
        insert as user new KT_WebhookLog__c(
            EventType__c = '突き合わせ',
            Result__c = 'OK 読んだ ' + fromKintone.size() + '、直した ' + changed.size() + '、消した ' + gone.size()
        );
        return hasNext ? lastRead : null;
    }
}
