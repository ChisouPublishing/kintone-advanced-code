"""受ける係：合言葉と形を確かめ、記録の番号だけを待ち行列へ入れる"""
import base64
import hmac
import json
import os

APP_ID = "69"  # 修理受付のアプリの番号に変える


def check(event):
    """正しい知らせなら（知らせの番号, 記録の番号）、違えば None を返す"""
    given = (event.get("pathParameters") or {}).get("key", "")
    if not hmac.compare_digest(given.encode(), os.environ["HOOK_KEY"].encode()):
        return None
    try:
        text = event.get("body") or ""
        if event.get("isBase64Encoded"):
            text = base64.b64decode(text).decode()
        body = json.loads(text)
        # 削除とコメントは recordId に、ほかは record の $id に番号が入る
        record_id = body.get("recordId") or body["record"]["$id"]["value"]
        if body["app"]["id"] != APP_ID or not record_id.isdecimal():
            return None
        return body["id"], record_id
    except (ValueError, KeyError, TypeError, AttributeError):
        return None


def handler(event, context, queue=None):
    found = check(event)
    if found is None:
        return {"statusCode": 404}  # 理由は返さない
    event_id, record_id = found
    if queue is None:
        import boto3

        queue = boto3.client("sqs")
    queue.send_message(
        QueueUrl=os.environ["QUEUE_URL"],
        MessageBody=json.dumps({"record_id": record_id}),
        MessageGroupId=record_id,  # 同じ記録の知らせは、順番に扱う
        MessageDeduplicationId=event_id,  # 同じ知らせは 1 度だけ
    )
    return {"statusCode": 200}
