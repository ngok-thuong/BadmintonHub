"""CANON "Bảng tin" of Smashers Q7 (F09 §6 CANON mapping), written by seed_canon after the club.

* pinned announcement by Minh Hoàng "Giải nội bộ tháng 12: đăng ký trước 30/11" (18 cảm xúc);
* Bích Phương's 9-second smash video on the 18/11 match, tagging Tuấn Kiệt: 24 cảm xúc
  (👍 12 · 🔥 7 · 🏸 4 · 😂 1) and 6 bình luận (3 gốc + 3 trả lời);
* Tuấn Kiệt's "Tìm kèo" with tonight's session; Văn Đức's "Hỏi đáp" about BG80 / Nanogy 98.

The video has no playable file in the seed (no ffmpeg needed): a generated PNG poster is stored
as its thumbnail so the feed renders, ``status='ready'``.
"""

import struct
import uuid
import zlib
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.db import new_id
from app.models import ClubMember, Comment, Post, PostMedia, PostTag, Reaction
from app.services.media.storage import storage


def poster_png(w: int = 640, h: int = 360) -> bytes:
    """A court-green gradient with a light diagonal, pure Python (no Pillow)."""
    rows = []
    for y in range(h):
        row = bytearray([0])
        for x in range(w):
            t = (x + y) / (w + h)
            r, g, b = int(14 + 30 * t), int(92 + 60 * t), int(64 + 20 * t)
            if abs((x - w * 0.55) - (y - h * 0.5) * 1.6) < 3:
                r, g, b = 230, 245, 235
            row += bytes((r, g, b))
        rows.append(bytes(row))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 6))
        + chunk(b"IEND", b"")
    )


async def seed_feed(
    db: AsyncSession,
    club_id: uuid.UUID,
    u: dict[str, uuid.UUID],
    at: "Clock",  # type: ignore[name-defined]  # noqa: F821
    *,
    match_id: uuid.UUID | None,
    tonight_id: uuid.UUID | None,
) -> int:
    if await db.scalar(select(Post.id).where(Post.club_id == club_id).limit(1)):
        return 0
    members = list(
        (
            await db.scalars(
                select(ClubMember.user_id)
                .where(ClubMember.club_id == club_id, ClubMember.status == "active")
                .order_by(ClubMember.joined_at)
            )
        ).all()
    )

    def post(key: str, type_: str, body: str, when: datetime, **kw: object) -> Post:
        p = Post(club_id=club_id, author_id=u[key], type=type_, body=body, status="published",
                 created_at=when, updated_at=when, **kw)  # fmt: skip
        db.add(p)
        return p

    def react(p: Post, mix: list[tuple[str, int]], skip: set[uuid.UUID]) -> None:
        total = sum(n for _, n in mix)
        pool = [m for m in members if m not in skip]
        if len(pool) < total:  # 24 cảm xúc in a 24-member club: the author's own counts too
            pool = members
        assert len(pool) >= total
        i = 0
        for kind, n in mix:
            for _ in range(n):
                db.add(Reaction(user_id=pool[i % len(pool)], target_type="post", target_id=p.id,
                                kind=kind, created_at=p.created_at))  # fmt: skip
                i += 1
        p.reaction_count = sum(n for _, n in mix)

    notice = post(
        "MH", "announcement",
        "Giải nội bộ tháng 12: đăng ký trước 30/11. Thi đấu đôi nam và đôi nam nữ, xếp nhánh "
        "theo Elo. Mỗi người đăng ký tối đa 2 nội dung. Kết quả tính Elo như trận xếp hạng.",
        at.at(-1, 21, 40), pinned=True, pinned_at=at.at(-1, 21, 41), pinned_by=u["MH"],
    )  # fmt: skip
    smash = post(
        "BP", "moment",
        "Pha smash khép lại game 3 của @Kiệt Smash tối qua ở Thần Sơn. 9 giây mà xem đi xem lại "
        "chục lần 🔥🏸",
        at.at(0, 13, 30), match_id=match_id,
    )  # fmt: skip
    find = post(
        "TK", "find_partner",
        "Tối nay còn đúng 1 slot! Ai trong khoảng Elo 1.250 – 1.650 vào gánh cùng anh em nhé. "
        "Huỷ trước 4 tiếng không tính phí.",
        at.at(0, 12, 0), session_id=tonight_id,
    )  # fmt: skip
    qa = post(
        "VD", "qa",
        "Vợt nặng đầu nên đan BG80 hay Nanogy 98? Đang căng 10,5 kg, đập thì sướng nhưng phòng "
        "thủ hơi đuối. Anh em tư vấn giúp 🙏",
        at.at(0, 9, 10),
    )  # fmt: skip
    await db.flush()
    db.add(PostTag(post_id=smash.id, user_id=u["TK"]))
    react(notice, [("like", 12), ("fire", 6)], {u["MH"]})
    react(smash, [("like", 12), ("fire", 7), ("shuttle", 4), ("haha", 1)], {u["BP"]})
    react(find, [("fire", 7), ("like", 4)], {u["TK"]})
    react(qa, [("like", 5), ("haha", 2)], {u["VD"]})

    # the video: poster only (see module docstring)
    mid = new_id()
    key = f"seed/feed/{mid}"
    st = storage()
    st.write_bytes(f"{key}/thumb.png", poster_png())
    db.add(
        PostMedia(
            id=mid, post_id=smash.id, uploader_id=u["BP"], club_id=club_id, purpose="post",
            kind="video", mime="video/mp4", size_bytes=18 * 1024 * 1024, status="ready",
            storage_key=f"{key}/source.mp4", thumbnail_key=f"{key}/thumb.png", width=1280,
            height=720, duration_ms=9000, upload_expires_at=smash.created_at,
            processed_at=smash.created_at, created_at=smash.created_at,
        )
    )  # fmt: skip

    def comment(p: Post, key: str, text: str, when: datetime, parent: Comment | None = None,
                likes: int = 0) -> Comment:  # fmt: skip
        c = Comment(id=new_id(), post_id=p.id, author_id=u[key], body=text, created_at=when,
                    updated_at=when, parent_id=parent.id if parent else None,
                    reaction_count=likes)  # fmt: skip
        db.add(c)
        p.comment_count += 1
        if parent is not None:
            parent.reply_count += 1
        pool = [m for m in members if m != u[key]]
        for i in range(likes):
            db.add(Reaction(user_id=pool[i], target_type="comment", target_id=c.id, kind="like",
                            created_at=when))  # fmt: skip
        return c

    smash.comment_count = find.comment_count = qa.comment_count = notice.comment_count = 0
    t = at.at(0, 13, 55)
    c1 = comment(smash, "TK", "Cảm ơn chị quay lại! Cú này em chờ cả game 3 mới có một quả lưới "
                 "cao vừa tay 😂", t, likes=5)  # fmt: skip
    c1.reply_count = 0
    comment(smash, "BP", "Quay chậm mới thấy em bật nhảy sớm hơn hẳn mọi khi. Tối nay nhớ giữ "
            "phong độ nha.", at.at(0, 14, 2), c1, likes=3)  # fmt: skip
    c2 = comment(smash, "VD", "Đứng ngay đường cầu mà không kịp giơ vợt. Game 3 thua 21–15 tâm "
                 "phục 😤", at.at(0, 14, 5), likes=8)  # fmt: skip
    c2.reply_count = 0
    comment(smash, "MH", "Clip này đưa vào tổng kết tháng 11. Giải nội bộ tháng 12 anh em nhớ "
            "đăng ký trước 30/11 nhé.", at.at(0, 14, 10), c2, likes=6)  # fmt: skip
    c3 = comment(smash, "HN", "Tối nay sân 3 & 4 tái đấu đúng cặp này. Lần này không dễ đâu 😏",
                 at.at(0, 14, 18), likes=4)  # fmt: skip
    c3.reply_count = 0
    comment(smash, "MQ", "App tính bọn mình 43% thắng thôi anh. Hôm qua cũng 43% đấy 😂",
            at.at(0, 14, 22), c3, likes=2)  # fmt: skip
    comment(qa, "HN", "BG80 căng 10 kg thôi, phòng thủ dễ thở hơn hẳn. Tối nay mang vợt ra mình "
            "cho thử.", at.at(0, 9, 40), likes=3)  # fmt: skip
    comment(qa, "LN", "Nanogy 98 bền hơn nhưng đập không đã bằng.", at.at(0, 10, 5))
    comment(find, "HoN", "Cho mình 1 slot nhé, 19:30 có mặt.", at.at(0, 12, 20))
    comment(notice, "TK", "Đăng ký đôi nam với Minh Quân nhé anh.", at.at(-1, 22, 5))
    await db.flush()
    return 4
