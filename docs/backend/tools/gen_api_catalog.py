"""Generate docs/backend/API-CATALOG.md from the "## 7. API" tables of docs/spec/features/F*.md.
Run from repo root:  python3 docs/backend/tools/gen_api_catalog.py
Re-run whenever a feature spec's API table changes; do not edit API-CATALOG.md by hand.
"""
import collections, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parents[3]
FEAT = ROOT / "docs/spec/features"
OUT = ROOT / "docs/backend/API-CATALOG.md"
ROW = re.compile(r"^\|\s*`?(GET|POST|PUT|PATCH|DELETE|WS|SSE)`?\s*\|\s*`([^`]+)`\s*\|\s*([^|]*)\|\s*([^|]*)\|\s*([^|]*)\|?", re.M)

rows = []
for f in sorted(FEAT.glob("F*.md")):
    lines = f.read_text(encoding="utf-8").splitlines()
    start = next((i for i, l in enumerate(lines) if re.match(r"^## 7\.", l)), None)
    if start is None:
        continue
    end = next((i for i in range(start + 1, len(lines)) if re.match(r"^## \d+\.", lines[i])), len(lines))
    for m in ROW.finditer("\n".join(lines[start:end])):
        method, path, perm, desc, err = (x.strip() for x in m.groups())
        path = path.replace("/api/v1", "")
        rows.append((f.name[:3], method, path, perm, desc, err))

def group(path: str) -> str:
    p = path.split("?")[0].strip("/").split("/")
    return p[0] if p else ""

seen, uniq = set(), []
for r in rows:
    k = (r[1], r[2].split("?")[0])
    if k in seen:
        continue
    seen.add(k); uniq.append(r)

by = collections.defaultdict(list)
for r in uniq:
    by[group(r[2])].append(r)

out = ["# Danh mục API (sinh tự động)", "",
       "> **Không sửa tay.** File này được sinh từ mục `## 7. API` của `docs/spec/features/F*.md` bằng `python3 docs/backend/tools/gen_api_catalog.py`.",
       f"> Tổng **{len(uniq)} endpoint** (đã bỏ trùng), tất cả nằm dưới tiền tố `/api/v1`. Quy ước chung xem [API-CONVENTIONS.md](API-CONVENTIONS.md).", "",
       "| Nhóm | Số endpoint |", "|---|---|"]
out += [f"| `/{g}` | {len(v)} |" for g, v in sorted(by.items(), key=lambda x: -len(x[1]))]
for g, v in sorted(by.items()):
    out += ["", f"## `/{g}`", "", "| Module | Method | Endpoint | Quyền | Mô tả | Lỗi chính |", "|---|---|---|---|---|---|"]
    for mod, method, path, perm, desc, err in sorted(v, key=lambda r: (r[2], r[1])):
        out.append(f"| {mod} | `{method}` | `{path}` | {perm} | {desc} | {err} |")
OUT.write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"{len(rows)} rows, {len(uniq)} unique → {OUT.relative_to(ROOT)}")
