"""SMTP email adapter (Gmail App Password, no own domain): a tiny in-process SMTP server checks
the real socket path (EHLO / AUTH / MAIL / RCPT / DATA), scripted replies check the
retryable / permanent classification used by the provider fallback (BR-01-34)."""

import base64
import email
import email.policy
import socketserver
import threading
from collections.abc import Iterator

import pytest

from app.core.config import settings
from app.integrations.email import (
    EmailPermanent,
    EmailRetryable,
    SmtpSender,
    build_email_senders,
    otp_email,
)

TO = "minh.quan@example.com"


class _Smtp(socketserver.StreamRequestHandler):
    """Just enough ESMTP: AUTH PLAIN/LOGIN, one message. Behaviour per server.mode."""

    def _say(self, line: str) -> None:
        self.wfile.write((line + "\r\n").encode())

    def handle(self) -> None:
        srv = self.server
        self._say("220 test ESMTP")
        while True:
            raw = self.rfile.readline()
            if not raw:
                return
            line = raw.decode().rstrip("\r\n")
            cmd = line.upper()
            if cmd.startswith(("EHLO", "HELO")):
                self.wfile.write(b"250-test\r\n250 AUTH PLAIN LOGIN\r\n")
            elif cmd.startswith("AUTH PLAIN"):
                parts = line.split(" ", 2)
                blob = parts[2] if len(parts) > 2 else self.rfile.readline().decode().strip()
                _, user, pwd = base64.b64decode(blob).decode().split("\0")
                srv.auth = (user, pwd)  # type: ignore[attr-defined]
                ok = srv.mode != "auth_fail" and pwd == "app-pass"  # type: ignore[attr-defined]
                self._say(
                    "235 2.7.0 Accepted" if ok else "535 5.7.8 Username and Password not accepted"
                )
            elif cmd.startswith("MAIL FROM"):
                self._say("250 OK")
            elif cmd.startswith("RCPT TO"):
                mode = srv.mode  # type: ignore[attr-defined]
                if mode == "rcpt_550":
                    self._say("550 5.1.1 The email account that you tried to reach does not exist")
                elif mode == "rcpt_450":
                    self._say(
                        "450 4.2.1 The user you are trying to contact is receiving mail too quickly"
                    )
                else:
                    self._say("250 OK")
            elif cmd == "DATA":
                if srv.mode == "quota":  # type: ignore[attr-defined]
                    self._say("550 5.4.5 Daily user sending limit exceeded")
                    continue
                self._say("354 go ahead")
                data = []
                while (row := self.rfile.readline()) not in (b".\r\n", b""):
                    data.append(row)
                srv.messages.append(b"".join(data))  # type: ignore[attr-defined]
                self._say("250 2.0.0 OK queued")
            elif cmd == "QUIT":
                self._say("221 bye")
                return
            else:
                self._say("250 OK")


class _Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True

    def __init__(self) -> None:
        super().__init__(("127.0.0.1", 0), _Smtp)
        self.mode = "ok"
        self.messages: list[bytes] = []
        self.auth: tuple[str, str] | None = None


@pytest.fixture
def smtp_server() -> Iterator[_Server]:
    srv = _Server()
    t = threading.Thread(target=srv.serve_forever, daemon=True)
    t.start()
    yield srv
    srv.shutdown()
    srv.server_close()


def _sender(srv: _Server, password: str = "app-pass") -> SmtpSender:
    return SmtpSender(
        "127.0.0.1", srv.server_address[1], "smashclub.test@gmail.com", password, security="none"
    )


async def test_smtp_sends_the_otp_mail(smtp_server):
    mid = await _sender(smtp_server).send(otp_email(TO, "482916", "login", "chal-123"))
    assert mid and "@gmail.com" in mid
    assert smtp_server.auth == ("smashclub.test@gmail.com", "app-pass")
    (raw,) = smtp_server.messages
    m = email.message_from_bytes(raw, policy=email.policy.default)
    assert m["To"] == TO
    assert m["Subject"] == "482916 là mã đăng nhập SmashClub"
    assert "smashclub.test@gmail.com" in m["From"]
    assert m["X-SmashClub-Challenge"] == "chal-123"
    assert m["Date"] is not None
    parts = {p.get_content_type(): p.get_content() for p in m.iter_parts()}
    assert "482916" in parts["text/plain"] and "482916" in parts["text/html"]
    assert "http" not in parts["text/plain"]  # no links (step 11)


@pytest.mark.parametrize(
    ("mode", "exc"),
    [
        ("auth_fail", EmailPermanent),  # wrong App Password: config error, stop
        ("rcpt_550", EmailPermanent),  # address does not exist: no fallback
        ("rcpt_450", EmailRetryable),  # throttled: next provider, same code
        ("quota", EmailRetryable),  # Gmail 550 5.4.5 daily limit: next provider
    ],
)
async def test_smtp_error_classification(smtp_server, mode, exc):
    smtp_server.mode = mode
    with pytest.raises(exc):
        await _sender(smtp_server).send(otp_email(TO, "111222", "login", "c1"))
    assert smtp_server.messages == []


async def test_smtp_unreachable_is_retryable():
    s = SmtpSender("127.0.0.1", 1, "a@gmail.com", "x", security="none")  # nothing listens on :1
    with pytest.raises(EmailRetryable):
        await s.send(otp_email(TO, "123456", "login", "c2"))


def test_build_senders_with_smtp(monkeypatch):
    monkeypatch.setattr(settings, "email_sender", "real")
    monkeypatch.setattr(settings, "resend_api_key", "")
    monkeypatch.setattr(settings, "brevo_api_key", "")
    monkeypatch.setattr(settings, "email_provider_order", "smtp")
    monkeypatch.setattr(settings, "smtp_username", "")
    monkeypatch.setattr(settings, "smtp_from", "")  # not from the local .env
    with pytest.raises(RuntimeError):
        build_email_senders()  # SMTP selected but no credentials
    monkeypatch.setattr(settings, "smtp_username", "smashclub.test@gmail.com")
    monkeypatch.setattr(settings, "smtp_password", "abcd efgh ijkl mnop")
    (s,) = build_email_senders()
    assert isinstance(s, SmtpSender) and s.host == "smtp.gmail.com" and s.port == 465
    assert s.from_addr == "smashclub.test@gmail.com"
    monkeypatch.setattr(settings, "resend_api_key", "re_x")
    monkeypatch.setattr(settings, "email_provider_order", "smtp,resend")
    assert [x.name for x in build_email_senders()] == ["smtp", "resend"]
