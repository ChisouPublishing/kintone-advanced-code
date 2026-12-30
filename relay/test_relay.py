"""中継の試験：python3 -m unittest test_relay"""
import base64
import json
import os
import unittest
from unittest import mock

import receive
import sync

RECORD = {
    "会社名": {"value": "あおば保育園"},
    "状況": {"value": "対応中"},
    "依頼内容": {"value": "エアコンから水が落ちてくる。"},
    "対応期限": {"value": None},
    "$revision": {"value": "2"},
}


def event(key="good-key", **changes):
    body = {"id": "event-1", "type": "UPDATE_RECORD", "app": {"id": "69"}, "record": {"$id": {"value": "9"}}}
    body.update(changes)
    return {"pathParameters": {"key": key}, "body": json.dumps(body)}


class ReceiveTest(unittest.TestCase):
    def setUp(self):
        env = mock.patch.dict(os.environ, HOOK_KEY="good-key", QUEUE_URL="queue")
        env.start()
        self.addCleanup(env.stop)
        self.queue = mock.Mock()

    def status(self, e):
        return receive.handler(e, None, self.queue)["statusCode"]

    def test_good(self):
        self.assertEqual(self.status(event()), 200)
        sent = self.queue.send_message.call_args.kwargs
        self.assertEqual(json.loads(sent["MessageBody"]), {"record_id": "9"})
        self.assertEqual((sent["MessageGroupId"], sent["MessageDeduplicationId"]), ("9", "event-1"))

    def test_delete_and_base64(self):
        e = event(record=None, recordId="10")
        e["body"] = base64.b64encode(e["body"].encode()).decode()
        e["isBase64Encoded"] = True
        self.assertEqual(self.status(e), 200)

    def test_refused(self):
        broken = {"pathParameters": {"key": "good-key"}, "body": "{"}
        for e in (
            event(key="bad"), event(key="日本語"), {"body": "{}"}, broken,
            event(app={"id": "2"}), event(recordId="9/../1"), event(record={}),
        ):
            self.assertEqual(self.status(e), 404)
        self.queue.send_message.assert_not_called()

    def test_queue_down(self):
        self.queue.send_message.side_effect = RuntimeError("待ち行列に入らない")
        with self.assertRaises(RuntimeError):  # 200 を返さない
            self.status(event())


class SyncTest(unittest.TestCase):
    def test_write(self):
        write = mock.Mock(return_value=200)
        sync.sync("9", lambda _: RECORD, write)
        method, path, fields = write.call_args.args
        self.assertEqual((method, path), ("PATCH", sync.OBJECT + "9"))
        self.assertEqual((fields["Name"], fields["DueDate__c"], fields["Revision__c"]), ("9 あおば保育園", None, 2))

    def test_deleted(self):
        for status in (204, 404):
            write = mock.Mock(return_value=status)
            sync.sync("9", lambda _: None, write)
            self.assertEqual(write.call_args.args, ("DELETE", sync.OBJECT + "9"))

    def test_read_not_found(self):
        env = dict(KINTONE_URL="https://kintone", KINTONE_TOKEN="t")
        with mock.patch.dict(os.environ, env), mock.patch.object(sync, "call") as call:
            call.return_value = (404, '{"code": "GAIA_RE01"}')
            self.assertIsNone(sync.read_kintone("9"))
            call.return_value = (404, "<html></html>")  # URL の間違いなど。写しは消さない
            with self.assertRaises(RuntimeError):
                sync.read_kintone("9")

    def test_failure_is_raised(self):
        with self.assertRaises(RuntimeError):
            sync.sync("9", lambda _: RECORD, lambda *_: 503)

    def test_token(self):
        env = dict(SALESFORCE_URL="https://sf", SALESFORCE_CLIENT_ID="id", SALESFORCE_CLIENT_SECRET="secret")
        with mock.patch.dict(os.environ, env), mock.patch.object(sync, "call") as call:
            call.side_effect = [(200, '{"access_token": "t"}'), (204, "")]
            self.assertEqual(sync.write_salesforce("DELETE", "/x"), 204)
            self.assertEqual(call.call_args.args[2]["Authorization"], "Bearer t")


if __name__ == "__main__":
    unittest.main()
