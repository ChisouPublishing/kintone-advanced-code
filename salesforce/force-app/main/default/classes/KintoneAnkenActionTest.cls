@IsTest
private class KintoneAnkenActionTest {
    private static HttpRequest sent;

    private class Answer implements HttpCalloutMock {
        private final Integer status;
        private final String body;
        Answer(Integer status, String body) {
            this.status = status;
            this.body = body;
        }
        public HttpResponse respond(HttpRequest request) {
            sent = request;
            HttpResponse response = new HttpResponse();
            response.setStatusCode(status);
            response.setBody(body);
            return response;
        }
    }

    private static KintoneAnkenAction.Output call(Integer status, String body) {
        Test.setMock(HttpCalloutMock.class, new Answer(status, body));
        KintoneAnkenAction.Input item = new KintoneAnkenAction.Input();
        item.opportunityId = '006000000000001AAA';
        item.name = '空調の入れ替え';
        item.accountName = 'こもれび旅館';
        item.amount = 1200000;
        item.closeDate = Date.newInstance(2026, 12, 29);
        return KintoneAnkenAction.run(new List<KintoneAnkenAction.Input>{ item })[0];
    }

    @IsTest
    static void sendsRecord() {
        KintoneAnkenAction.Output output = call(200, '{"id":"12","revision":"1"}');
        Assert.areEqual('12', output.recordId);
        Assert.isTrue(sent.getBody().contains('"成立日":{"value":"2026-12-29"}'));
        Assert.isTrue(sent.getBody().contains('"金額":{"value":1200000}'));
    }

    @IsTest
    static void treatsDuplicateAsDone() {
        KintoneAnkenAction.Output output = call(400, '{"code":"CB_VA01","message":"入力内容が正しくありません。","errors":{"record.商談ID.value":{"messages":["値がほかのレコードと重複しています。"]}}}');
        Assert.areEqual('OK 登録済み', output.result);
    }

    @IsTest
    static void leavesReason() {
        Assert.areEqual('NG 403 実行できません', call(403, '{"code":"GAIA_NO01","message":"実行できません"}').result);
        Assert.isTrue(call(200, 'JSON ではない').result.startsWith('NG '));
    }
}
