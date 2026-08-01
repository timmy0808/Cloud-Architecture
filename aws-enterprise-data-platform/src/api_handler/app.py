import json
import os
from datetime import datetime, timezone
from typing import Any

import boto3

sqs = boto3.client("sqs")
QUEUE_URL = os.environ["QUEUE_URL"]
REQUIRED_FIELDS = {"event_type", "source", "patient_token", "result", "event_time"}


def response(status: int, body: dict[str, Any]) -> dict[str, Any]:
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def lambda_handler(event: dict[str, Any], _context: Any) -> dict[str, Any]:
    try:
        payload = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return response(400, {"error": "Request body must be valid JSON"})

    missing = sorted(REQUIRED_FIELDS - payload.keys())
    if missing:
        return response(400, {"error": "Missing required fields", "fields": missing})

    payload["ingested_at"] = datetime.now(timezone.utc).isoformat()
    sqs.send_message(
        QueueUrl=QUEUE_URL,
        MessageBody=json.dumps(payload),
        MessageAttributes={
            "event_type": {"DataType": "String", "StringValue": str(payload["event_type"])}
        },
    )
    return response(202, {"status": "accepted"})
