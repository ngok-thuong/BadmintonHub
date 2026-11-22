"""Write the OpenAPI document (contract source of truth, CLAUDE.md) to a file."""

import json
import sys
from pathlib import Path

from app.main import app


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "openapi.json")
    out.write_text(json.dumps(app.openapi(), ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    print(f"wrote {out}")  # noqa: T201


if __name__ == "__main__":
    main()
