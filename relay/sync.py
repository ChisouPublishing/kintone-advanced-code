"""写す係：Kintone から読み直し、Salesforce の「修理の状況」へ写す"""
import json
import os
import urllib.error
import urllib.parse
import urllib.request

APP_ID = "69"  # 修理受付のアプリの番号に変える
OBJECT = "/services/data/v68.0/sobjects/KT_Repair__c/ReceiptNo__c/"


def call(url, method="GET", headers=None, data=None):
    """（状態の番号, 本文）を返す"""
    request = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return response.status, response.read().decode()
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode()


def read_kintone(record_id):
    """記録を読む。消えていたら None"""
    url = f"{os.environ['KINTONE_URL']}/k/v1/record.json?app={APP_ID}&id={record_id}"
    status, body = call(url, headers={"X-Cybozu-API-Token": os.environ["KINTONE_TOKEN"]})
    if status == 404 and "GAIA_RE01" in body:  # その番号の記録がない
        return None
    if status != 200:
        raise RuntimeError(f"Kintone {status}")
    return json.loads(body)["record"]


def write_salesforce(method, path, fields=None):
    """クライアントの番号と秘密でトークンを受け取り、Salesforce を呼ぶ"""
    base = os.environ["SALESFORCE_URL"]
    form = {
        "grant_type": "client_credentials",
        "client_id": os.environ["SALESFORCE_CLIENT_ID"],
        "client_secret": os.environ["SALESFORCE_CLIENT_SECRET"],
    }
    status, body = call(f"{base}/services/oauth2/token", "POST", data=urllib.parse.urlencode(form).encode())
    if status != 200:
        raise RuntimeError(f"Salesforce のトークン {status}")
    headers = {
        "Authorization": "Bearer " + json.loads(body)["access_token"],
        "Content-Type": "application/json",
    }
    data = None if fields is None else json.dumps(fields).encode()
    return call(base + path, method, headers, data)[0]


def sync(record_id, read=read_kintone, write=write_salesforce):
    record = read(record_id)
    if record is None:
        status = write("DELETE", OBJECT + record_id)
        done = status in (204, 404)  # もう無いなら、それでよい
    else:
        value = lambda code: record[code]["value"]
        status = write(
            "PATCH",
            OBJECT + record_id,
            {
                "Name": f"{record_id} {value('会社名')}"[:80],
                "Company__c": value("会社名"),
                "Status__c": value("状況"),
                "Request__c": value("依頼内容"),
                "DueDate__c": value("対応期限") or None,
                "Revision__c": int(value("$revision")),
            },
        )
        done = status in (200, 201, 204)
    if not done:
        raise RuntimeError(f"Salesforce {status}")  # 失敗は、待ち行列に戻してやり直す
    return status


def handler(event, context):
    for message in event["Records"]:
        sync(json.loads(message["body"])["record_id"])
