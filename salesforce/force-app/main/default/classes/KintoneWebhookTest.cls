@IsTest
private class KintoneWebhookTest {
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

    private static String record(String status, Integer revision) {
        return '{"record":{"$id":{"value":"5"},"$revision":{"value":"' + revision + '"},"会社名":{"value":"会社A"},' +
            '"状況":{"value":"' + status + '"},"依頼内容":{"value":"水が漏れる"},"対応期限":{"value":"2027-01-08"}}}';
    }

    private static String notice(String eventId, String app) {
        return '{"id":"' + eventId + '","type":"UPDATE_RECORD","app":{"id":"' + app + '"},"record":{"$id":{"value":"5"},"状況":{"value":"うその状況"}}}';
    }

    private static Integer post(String body) {
        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();
        RestContext.request.addHeader('User-Agent', 'test');
        RestContext.request.requestBody = Blob.valueOf(body);
        KintoneWebhook.receive();
        return RestContext.response.statusCode;
    }

    @IsTest
    static void readsAgainInsteadOfTrustingBody() {
        Test.setMock(HttpCalloutMock.class, new Answer(200, record('対応中', 3)));
        Test.startTest();
        Assert.areEqual(200, post(notice('e1', KintoneRepairSync.APP_ID)));
        Test.stopTest();
        KT_Repair__c saved = [SELECT Status__c, DueDate__c, Revision__c FROM KT_Repair__c WHERE ReceiptNo__c = '5'];
        Assert.areEqual('対応中', saved.Status__c);
        Assert.areEqual(Date.newInstance(2027, 1, 8), saved.DueDate__c);
        Assert.areEqual('OK 対応中', [SELECT Result__c FROM KT_WebhookLog__c].Result__c);
    }

    @IsTest
    static void ignoresSameNoticeTwice() {
        Test.setMock(HttpCalloutMock.class, new Answer(200, record('対応中', 3)));
        Test.startTest();
        post(notice('e1', KintoneRepairSync.APP_ID));
        Assert.areEqual(200, post(notice('e1', KintoneRepairSync.APP_ID)));
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM KT_WebhookLog__c]);
    }

    @IsTest
    static void refusesOtherAppAndBrokenBody() {
        Assert.areEqual(400, post(notice('e1', '999')));
        Assert.areEqual(400, post('こわれた本文'));
        Assert.areEqual(0, [SELECT COUNT() FROM KT_WebhookLog__c]);
    }

    @IsTest
    static void tellsFailureWhenLogIsNotSaved() {
        Assert.areEqual(500, post(notice('e'.repeat(300), KintoneRepairSync.APP_ID)));
        Assert.areEqual(0, [SELECT COUNT() FROM KT_WebhookLog__c]);
    }

    @IsTest
    static void keepsNewerRevision() {
        insert new KT_Repair__c(Name = '5', ReceiptNo__c = '5', Status__c = '完了', Revision__c = 9);
        Test.setMock(HttpCalloutMock.class, new Answer(200, record('対応中', 3)));
        Test.startTest();
        KintoneRepairSync.sync('5');
        Test.stopTest();
        Assert.areEqual('完了', [SELECT Status__c FROM KT_Repair__c].Status__c);
    }

    @IsTest
    static void deletesWhenKintoneHasNoRecord() {
        insert new KT_Repair__c(Name = '5', ReceiptNo__c = '5');
        Test.setMock(HttpCalloutMock.class, new Answer(404, '{"code":"GAIA_RE01","message":"なし"}'));
        Test.startTest();
        KintoneRepairSync.sync('5');
        Test.stopTest();
        Assert.areEqual(0, [SELECT COUNT() FROM KT_Repair__c]);
    }

    @IsTest
    static void leavesReasonWhenRefused() {
        Test.setMock(HttpCalloutMock.class, new Answer(403, '{"code":"GAIA_NO01","message":"実行できません"}'));
        Assert.isTrue(KintoneRepairSync.sync('5').startsWith('NG 403'));
    }
}
