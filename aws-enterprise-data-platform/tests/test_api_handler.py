import importlib.util
import json
import os
from pathlib import Path
from unittest.mock import Mock

os.environ.setdefault("QUEUE_URL", "https://example.invalid/queue")
os.environ.setdefault("AWS_DEFAULT_REGION", "us-west-2")
os.environ.setdefault("AWS_ACCESS_KEY_ID", "testing")
os.environ.setdefault("AWS_SECRET_ACCESS_KEY", "testing")
os.environ.setdefault("AWS_EC2_METADATA_DISABLED", "true")

project_root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location(
    "api_app", project_root / "src/api_handler/app.py"
)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
module.sqs = Mock()


def test_rejects_missing_fields():
    result = module.lambda_handler({"body": json.dumps({"event_type": "x"})}, None)
    assert result["statusCode"] == 400


def test_accepts_valid_event():
    payload = {
        "event_type": "diagnostic_result",
        "source": "instrument-1",
        "patient_token": "token-1",
        "result": "compatible",
        "event_time": "2026-07-30T14:00:00Z",
    }
    result = module.lambda_handler({"body": json.dumps(payload)}, None)
    assert result["statusCode"] == 202
    module.sqs.send_message.assert_called()
