"""send_email_otp (F01 UC-01-08 steps 11–15, BR-01-34). Enqueued by ``ArqEmailDispatcher``
with the code Fernet-encrypted; registered with ``keep_result=0`` so ARQ drops the payload once
the job finishes."""

import uuid
from typing import Any

from app.core.db import SessionLocal
from app.core.redis import redis_client
from app.integrations.email import build_email_senders
from app.services.identity.email_delivery import EmailJob, deliver_email_otp


async def send_email_otp(
    ctx: dict[str, Any], challenge_id: str, code_enc: str, send_count: int
) -> str:
    job = EmailJob(uuid.UUID(challenge_id), code_enc, send_count)
    return await deliver_email_otp(SessionLocal, redis_client(), build_email_senders(), job)
