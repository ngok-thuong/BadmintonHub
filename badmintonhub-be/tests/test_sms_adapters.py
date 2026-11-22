"""SMS provider adapters against a mocked HTTP transport (no network, no real keys)."""

import json

import httpx
import pytest

from app.core.config import settings
from app.integrations.sms import (
    ConsoleSms,
    DeliveryError,
    EsmsVn,
    SpeedSms,
    build_sms_sender,
)


def mock_client(handler) -> httpx.AsyncClient:
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


async def test_speedsms_success_request_shape():
    seen: dict = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["url"] = str(req.url)
        seen["auth"] = req.headers["authorization"]
        seen["body"] = json.loads(req.content)
        return httpx.Response(200, json={"status": "success", "code": "00", "data": {}})

    s = SpeedSms("tok-abc", sender="SMASH", sms_type=3, client=mock_client(handler))
    await s.send("+84901234567", "123456")
    assert seen["url"] == "https://api.speedsms.vn/index.php/sms/send"
    assert seen["auth"].startswith("Basic ")  # base64("tok-abc:x")
    assert seen["body"]["to"] == ["84901234567"] and seen["body"]["sms_type"] == 3
    assert seen["body"]["sender"] == "SMASH" and "123456" in seen["body"]["content"]


@pytest.mark.parametrize(
    "resp",
    [
        httpx.Response(200, json={"status": "error", "code": "101"}),
        httpx.Response(500, text="oops"),
        httpx.Response(200, text="not json"),
        httpx.Response(200, json=["x"]),
    ],
)
async def test_speedsms_failures_raise_delivery_error(resp):
    s = SpeedSms("tok", client=mock_client(lambda r: resp))
    with pytest.raises(DeliveryError):
        await s.send("+84901234567", "123456")


async def test_speedsms_network_error_is_delivery_error():
    def handler(req):
        raise httpx.ConnectError("down")

    with pytest.raises(DeliveryError):
        await SpeedSms("tok", client=mock_client(handler)).send("+84901234567", "123456")


async def test_esms_success_request_shape():
    seen: dict = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["body"] = json.loads(req.content)
        return httpx.Response(200, json={"CodeResult": "100", "SMSID": "1"})

    e = EsmsVn("key", "secret", brandname="SMASH", sms_type="2", client=mock_client(handler))
    await e.send("+84901234567", "654321")
    b = seen["body"]
    assert b["ApiKey"] == "key" and b["SecretKey"] == "secret"
    assert b["Phone"] == "84901234567" and b["SmsType"] == "2" and b["Brandname"] == "SMASH"
    assert "654321" in b["Content"]


async def test_esms_rejected_code_raises():
    e = EsmsVn(
        "k", "s", client=mock_client(lambda r: httpx.Response(200, json={"CodeResult": "104"}))
    )
    with pytest.raises(DeliveryError):
        await e.send("+84901234567", "123456")


def test_factory_defaults_to_console_and_validates(monkeypatch):
    assert isinstance(build_sms_sender("console"), ConsoleSms)
    monkeypatch.setattr(settings, "speedsms_access_token", "")
    with pytest.raises(RuntimeError):
        build_sms_sender("speedsms")
    monkeypatch.setattr(settings, "speedsms_access_token", "t")
    assert isinstance(build_sms_sender("speedsms"), SpeedSms)
    monkeypatch.setattr(settings, "esms_api_key", "k")
    monkeypatch.setattr(settings, "esms_secret_key", "s")
    assert isinstance(build_sms_sender("esms"), EsmsVn)
    with pytest.raises(RuntimeError):
        build_sms_sender("twilio")


async def test_error_log_does_not_leak_code(capsys):
    s = SpeedSms("tok", client=mock_client(lambda r: httpx.Response(200, json={"status": "error"})))
    with pytest.raises(DeliveryError) as ei:
        await s.send("+84901234567", "987654")
    assert "987654" not in str(ei.value)
    out = capsys.readouterr()
    assert "987654" not in out.out + out.err
