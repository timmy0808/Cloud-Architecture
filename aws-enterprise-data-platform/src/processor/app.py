import json
import os
from datetime import datetime, timezone
from typing import Any
from uuid import uuid4

import boto3

s3 = boto3.client("s3")
BUCKET = os.environ["RAW_BUCKET"]


def lambda_handler(event: dict[str, Any], _context: Any) -> dict[str, Any]:
    processed = 0
    batch_item_failures = []

    for record in event.get("Records", []):
        try:
            payload = json.loads(record["body"])
            event_time = payload.get("event_time") or datetime.now(timezone.utc).isoformat()
            dt = datetime.fromisoformat(event_time.replace("Z", "+00:00"))
            key = (
                f"diagnostic-events/year={dt:%Y}/month={dt:%m}/day={dt:%d}/"
                f"hour={dt:%H}/{uuid4()}.json"
            )
            s3.put_object(
                Bucket=BUCKET,
                Key=key,
                Body=(json.dumps(payload) + "\n").encode("utf-8"),
                ContentType="application/json",
                ServerSideEncryption="aws:kms",
                SSEKMSKeyId=os.environ["KMS_KEY_ARN"],
            )
            processed += 1
        # Any record-level failure must be reported so Lambda retries only that
        # SQS message instead of replaying successful records in the same batch.
        except Exception:
            batch_item_failures.append({"itemIdentifier": record.get("messageId", "")})

    return {
        "processed": processed,
        "batchItemFailures": batch_item_failures,
    }
