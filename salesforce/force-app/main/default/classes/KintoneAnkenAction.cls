/** フローから呼び、商談 1 件を Kintone の「案件」へ登録する */
public with sharing class KintoneAnkenAction {
    private static final String APP_ID = '71'; // 案件のアプリの番号に変える

    public class Input {
        @InvocableVariable(label='商談 ID' required=true)
        public Id opportunityId;
        @InvocableVariable(label='件名' required=true)
        public String name;
        @InvocableVariable(label='取引先名')
        public String accountName;
        @InvocableVariable(label='金額')
        public Decimal amount;
        @InvocableVariable(label='成立日')
        public Date closeDate;
    }

    public class Output {
        @InvocableVariable(label='案件番号')
        public String recordId;
        @InvocableVariable(label='結果')
        public String result;
    }

    @InvocableMethod(label='Kintone に案件を作る' category='Kintone' callout=true)
    public static List<Output> run(List<Input> inputs) {
        List<Output> outputs = new List<Output>();
        for (Input item : inputs) {
            outputs.add(send(item));
        }
        return outputs;
    }

    private static Output send(Input item) {
        Output output = new Output();
        try {
            HttpRequest request = new HttpRequest();
            request.setEndpoint('callout:KT_Anken/k/v1/record.json');
            request.setMethod('POST');
            request.setHeader('Content-Type', 'application/json');
            request.setTimeout(20000);
            request.setBody(JSON.serialize(new Map<String, Object>{ 'app' => APP_ID, 'record' => toRecord(item) }));
            HttpResponse response = new Http().send(request);
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());

            if (response.getStatusCode() == 200) {
                output.recordId = (String) body.get('id');
                output.result = 'OK 登録した';
            } else if (response.getBody().contains('record.商談ID.value') && response.getBody().contains('重複')) {
                output.result = 'OK 登録済み'; // 同じ商談は 2 度入れない
            } else {
                output.result = ('NG ' + response.getStatusCode() + ' ' + body.get('message')).left(255);
            }
        } catch (Exception e) {
            output.result = ('NG ' + e.getMessage()).left(255);
        }
        return output;
    }

    private static Map<String, Object> toRecord(Input item) {
        return new Map<String, Object>{
            '商談ID' => value(item.opportunityId),
            '件名' => value(item.name),
            '取引先名' => value(item.accountName),
            '金額' => value(item.amount),
            '成立日' => value(item.closeDate == null ? null : String.valueOf(item.closeDate))
        };
    }

    private static Map<String, Object> value(Object v) {
        return new Map<String, Object>{ 'value' => v };
    }
}
