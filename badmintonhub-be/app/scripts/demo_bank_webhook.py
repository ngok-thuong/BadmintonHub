"""Demo helper for J4 (nạp quỹ): plays the bank and posts a signed "tiền về" notice to
``/api/v1/webhooks/bank/demo`` for the CANON fund seeded by ``seed_canon``.

    uv run python -m app.scripts.demo_bank_webhook "SMQ7 K7P2QX" 150000
    uv run python -m app.scripts.demo_bank_webhook "SMQ7 K7P2QX" 150000 --api http://127.0.0.1:8010

The transfer content is what the app shows on the top-up screen. Dev / demo only: the secret is
the seed's (``SEED_WEBHOOK_SECRET``), never a real provider's.
"""

import argparse
import json
import os
import time
import uuid
from datetime import UTC, datetime

import httpx

from app.scripts.seed_canon import DEFAULT_WEBHOOK_SECRET, Q7_ACCOUNT_NO, WEBHOOK_PROVIDER
from app.services.fund.reconciliation import signature_of


def build(
    content: str,
    amount: int,
    *,
    account_no: str = Q7_ACCOUNT_NO,
    secret: str = DEFAULT_WEBHOOK_SECRET,
    txn_id: str | None = None,
    now: float | None = None,
) -> tuple[bytes, dict[str, str]]:
    """Body + headers exactly as ``ReconciliationService.ingest`` verifies them."""
    ts = now if now is not None else time.time()
    raw = json.dumps(
        {
            "provider_txn_id": txn_id or f"demo-{uuid.uuid4().hex[:16]}",
            "account_no": account_no,
            "amount": amount,
            "content": content,
            "booked_at": datetime.fromtimestamp(ts, UTC).isoformat(),
        },
        ensure_ascii=False,
    ).encode()
    headers = {
        "Content-Type": "application/json",
        "X-Signature": signature_of(secret, raw),
        "X-Timestamp": str(int(ts)),
    }
    return raw, headers


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("content", help='transfer content, e.g. "SMQ7 K7P2QX"')
    ap.add_argument("amount", type=int, help="VND, e.g. 150000")
    ap.add_argument("--api", default="http://127.0.0.1:8010", help="API base URL")
    args = ap.parse_args()
    raw, headers = build(
        args.content,
        args.amount,
        secret=os.environ.get("SEED_WEBHOOK_SECRET", DEFAULT_WEBHOOK_SECRET),
    )
    r = httpx.post(
        f"{args.api.rstrip('/')}/api/v1/webhooks/bank/{WEBHOOK_PROVIDER}",
        content=raw,
        headers=headers,
        timeout=15,
    )
    print(r.status_code, r.text)  # noqa: T201


if __name__ == "__main__":
    main()
