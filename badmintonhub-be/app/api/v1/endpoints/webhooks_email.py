"""POST /webhooks/email/{provider} (F01 §7, UC-01-08 step 16): bounce / complaint events."""

from typing import Annotated, Literal

from fastapi import APIRouter, Query, Request
from pydantic import BaseModel

from app.core.deps import DbSession, RedisDep
from app.services.identity.email_webhooks import handle_email_webhook

router = APIRouter(tags=["webhooks"])


class EmailWebhookAckOut(BaseModel):
    ok: bool = True
    suppressed: int


@router.post("/webhooks/email/{provider}", response_model=EmailWebhookAckOut)
async def email_webhook(
    provider: Literal["resend", "brevo"],
    request: Request,
    db: DbSession,
    redis: RedisDep,
    token: Annotated[str | None, Query(max_length=256)] = None,
) -> EmailWebhookAckOut:
    body = await request.body()
    n = await handle_email_webhook(db, redis, provider, request.headers, body, token)
    await db.commit()
    return EmailWebhookAckOut(suppressed=n)
