import importlib.util
import json
import os
from pathlib import Path
from unittest.mock import Mock

os.environ.setdefault("RAW_BUCKET", "test-raw-bucket")
os.environ.setdefault("KMS_KEY_ARN", "arn:aws:kms:us-west-2:123456789012:key/test")
os.environ.setdefault("AWS_DEFAULT_REGION", "us-west-2")
os.environ.setdefault("AWS_ACCESS_KEY_ID", "testing")
os.environ.setdefault("AWS_SECRET_ACCESS_KEY", "testing")
os.environ.setdefault("AWS_EC2_METADATA_DISABLED", "true")

project_root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "processor_app", project_root / "src/processor/app.py"
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def setup_function():
    module.s3 = Mock()


def record(message_id, body):
    return {"messageId": message_id, "body": body}


def test_processes_valid_record():
    payload = {
        "event_type": "diagnostic_result",
        "event_time": "2026-07-30T14:00:00Z",
    }

    result = module.lambda_handler(
        {"Records": [record("message-1", json.dumps(payload))]}, None
    )

    assert result == {"processed": 1, "batchItemFailures": []}
    put = module.s3.put_object.call_args.kwargs
    assert put["Bucket"] == "test-raw-bucket"
    assert put["Key"].startswith(
        "diagnostic-events/year=2026/month=07/day=30/hour=14/"
    )
    assert put["ServerSideEncryption"] == "aws:kms"
    assert put["SSEKMSKeyId"] == os.environ["KMS_KEY_ARN"]


def test_reports_only_malformed_record_as_failed():
    valid = json.dumps(
        {
            "event_type": "diagnostic_result",
            "event_time": "2026-07-30T14:00:00Z",
        }
    )

    result = module.lambda_handler(
        {
            "Records": [
                record("bad-message", "{not-json"),
                record("good-message", valid),
            ]
        },
        None,
    )

    assert result == {
        "processed": 1,
        "batchItemFailures": [{"itemIdentifier": "bad-message"}],
    }
    module.s3.put_object.assert_called_once()


def test_reports_invalid_timestamp_as_failed():
    payload = json.dumps({"event_time": "not-a-timestamp"})

    result = module.lambda_handler(
        {"Records": [record("message-1", payload)]}, None
    )

    assert result == {
        "processed": 0,
        "batchItemFailures": [{"itemIdentifier": "message-1"}],
    }
    module.s3.put_object.assert_not_called()


def test_reports_s3_write_failure():
    module.s3.put_object.side_effect = RuntimeError("S3 unavailable")
    payload = json.dumps({"event_time": "2026-07-30T14:00:00Z"})

    result = module.lambda_handler(
        {"Records": [record("message-1", payload)]}, None
    )

    assert result == {
        "processed": 0,
        "batchItemFailures": [{"itemIdentifier": "message-1"}],
    }


def test_empty_batch():
    assert module.lambda_handler({}, None) == {
        "processed": 0,
        "batchItemFailures": [],
    }
