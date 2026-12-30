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
        Integer nextId;
        try {
            nextId = run(lastId);
        } catch (Exception e) {
            leave('NG ' + e.getMessage()); // 理由を残す。続きは読まない
        }
        if (nextId != null) {
            System.enqueueJob(new KintoneReconcile(nextId)); // 続きは次の仕事で読む
        }
    }

    // lastId より後の 1 ページを直す。続きがあれば、最後の番号を返す
    @TestVisible
    private static Integer run(Integer lastId) {
        // 先に、いまある写しを数える。読んでいる間に増えた写しを、消さないため
        List<KT_Repair__c> before = [SELECT ReceiptNo__c FROM KT_Repair__c];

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
        for (KT_Repair__c here : before) {
            if (here.ReceiptNo__c == null || !here.ReceiptNo__c.isNumeric()) {
                continue; // 手で作られた行には触らない
            }
            Integer no = Integer.valueOf(here.ReceiptNo__c);
            if (no > lastId && (!hasNext || no <= lastRead) && !fromKintone.containsKey(here.ReceiptNo__c)) {
                gone.add(here);
            }
        }
        Map<String, Decimal> revisions = new Map<String, Decimal>();
        for (KT_Repair__c here : [SELECT ReceiptNo__c, Revision__c FROM KT_Repair__c WHERE ReceiptNo__c IN :fromKintone.keySet() FOR UPDATE]) {
            revisions.put(here.ReceiptNo__c, here.Revision__c);
        }
        for (KT_Repair__c repair : fromKintone.values()) {
            Decimal here = revisions.get(repair.ReceiptNo__c);
            if (here == null || here < repair.Revision__c) {
                changed.add(repair); // 写しがないか、写しのほうが古い
            }
        }

        // 1 件が断られても、残りは直す
        List<String> errors = new List<String>();
        for (Database.UpsertResult result : Database.upsert(changed, KT_Repair__c.ReceiptNo__c, false, AccessLevel.USER_MODE)) {
            if (!result.isSuccess()) {
                errors.add(result.getErrors()[0].getMessage());
            }
        }
        Integer fixed = changed.size() - errors.size();
        Integer upsertErrors = errors.size();
        for (Database.DeleteResult result : Database.delete(gone, false, AccessLevel.USER_MODE)) {
            if (!result.isSuccess()) {
                errors.add(result.getErrors()[0].getMessage());
            }
        }
        Integer removed = gone.size() - (errors.size() - upsertErrors);
        String counts = '読んだ ' + fromKintone.size() + '、直した ' + fixed + '、消した ' + removed;
        leave(errors.isEmpty() ? 'OK ' + counts : 'NG ' + counts + '、できなかった ' + errors.size() + ' ' + errors[0]);
        return hasNext ? lastRead : null;
    }

    private static void leave(String result) {
        insert as user new KT_WebhookLog__c(EventType__c = '突き合わせ', Result__c = result.left(255));
    }
}
