@IsTest
private class KintoneReconcileTest {
    private class Answer implements HttpCalloutMock {
        private final Integer status;
        private final String body;
        Answer(Integer status, String body) {
            this.status = status;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(status);
            response.setBody(body);
            return response;
        }
    }

    private static String record(Integer id, Integer revision, String status) {
        return '{"$id":{"value":"' + id + '"},"$revision":{"value":"' + revision + '"},"会社名":{"value":"会社A"},"状況":{"value":"' + status + '"}}';
    }

    @IsTest
    static void fixesMissingOldAndGone() {
        insert new List<KT_Repair__c>{
            new KT_Repair__c(Name = '1', ReceiptNo__c = '1', Status__c = '未対応', Revision__c = 1),
            new KT_Repair__c(Name = '2', ReceiptNo__c = '2', Status__c = '未対応', Revision__c = 4),
            new KT_Repair__c(Name = '9', ReceiptNo__c = '9', Status__c = '未対応', Revision__c = 1)
        };
        Test.setMock(HttpCalloutMock.class, new Answer(200, '{"records":[' + record(1, 2, '完了') + ',' + record(2, 4, '未対応') + ',' + record(3, 1, '対応中') + ']}'));
        Test.startTest();
        System.enqueueJob(new KintoneReconcile());
        Test.stopTest();
        Map<String, String> after = new Map<String, String>();
        for (KT_Repair__c repair : [SELECT ReceiptNo__c, Status__c FROM KT_Repair__c]) {
            after.put(repair.ReceiptNo__c, repair.Status__c);
        }
        Assert.areEqual(new Map<String, String>{ '1' => '完了', '2' => '未対応', '3' => '対応中' }, after);
        Assert.areEqual('OK 読んだ 3、直した 2、消した 1', [SELECT Result__c FROM KT_WebhookLog__c].Result__c);
    }

    @IsTest
    static void readsNextPageAndKeepsLaterRecords() {
        insert new KT_Repair__c(Name = '900', ReceiptNo__c = '900', Revision__c = 1);
        List<String> page = new List<String>();
        for (Integer i = 1; i <= 500; i++) {
            page.add(record(i, 1, '未対応'));
        }
        Test.setMock(HttpCalloutMock.class, new Answer(200, '{"records":[' + String.join(page, ',') + ']}'));
        Test.startTest();
        Assert.areEqual(500, KintoneReconcile.run(0));
        Test.stopTest();
        Assert.areEqual(501, [SELECT COUNT() FROM KT_Repair__c]);
    }

    @IsTest
    static void deletesNothingWhenRefused() {
        insert new KT_Repair__c(Name = '1', ReceiptNo__c = '1');
        Test.setMock(HttpCalloutMock.class, new Answer(403, '{}'));
        try {
            KintoneReconcile.run(0);
            Assert.fail('止まるはず');
        } catch (CalloutException e) {
            Assert.areEqual(1, [SELECT COUNT() FROM KT_Repair__c]);
        }
    }

    @IsTest
    static void leavesReasonAndKeepsRowsMadeByHand() {
        insert new KT_Repair__c(Name = '手で作った行');
        Test.setMock(HttpCalloutMock.class, new Answer(403, '{}'));
        Test.startTest();
        System.enqueueJob(new KintoneReconcile());
        Test.stopTest();
        Assert.isTrue([SELECT Result__c FROM KT_WebhookLog__c].Result__c.startsWith('NG Kintone から読めませんでした'));
        Assert.areEqual(1, [SELECT COUNT() FROM KT_Repair__c]);
    }

    @IsTest
    static void keepsNewerCopyAndCutsLongText() {
        insert new KT_Repair__c(Name = '1', ReceiptNo__c = '1', Status__c = '完了', Revision__c = 9);
        insert new KT_Repair__c(Name = '手で作った行');
        String longer = '{"$id":{"value":"2"},"$revision":{"value":"1"},"依頼内容":{"value":"' + 'あ'.repeat(5001) + '"}}';
        Test.setMock(HttpCalloutMock.class, new Answer(200, '{"records":[' + record(1, 2, '対応中') + ',' + longer + ']}'));
        Test.startTest();
        KintoneReconcile.run(0);
        Test.stopTest();
        Assert.areEqual('完了', [SELECT Status__c FROM KT_Repair__c WHERE ReceiptNo__c = '1'].Status__c);
        Assert.areEqual(5000, [SELECT Request__c FROM KT_Repair__c WHERE ReceiptNo__c = '2'].Request__c.length());
        Assert.areEqual(3, [SELECT COUNT() FROM KT_Repair__c]);
    }

    @IsTest
    static void runsOnSchedule() {
        Test.setMock(HttpCalloutMock.class, new Answer(200, '{"records":[]}'));
        Test.startTest();
        System.schedule('KintoneReconcileTest', '0 0 6 * * ?', new KintoneReconcileDaily());
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name = 'KintoneReconcileTest']);
    }
}
