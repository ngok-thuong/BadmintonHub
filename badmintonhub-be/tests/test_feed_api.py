"""F09 feed acceptance criteria (§10): feed order / filter / access, posting rules, reactions,
comments (2 levels), pins, edit / delete / hide, reports and auto-hide, public feed, blocks."""

from datetime import timedelta

from sqlalchemy import func, select, update

from app.core.db import utcnow
from app.models import AuditLog, Comment, Notification, Post, Report, UserBlock
from app.services.social import moderation
from app.services.social.posts import mentioned_ids
from app.workers.jobs.feed import unpin_expired
from app.workers.jobs.platform import relay_outbox
from tests.feed_helpers import (
    API,
    MP4,
    confirmed_match,
    feed,
    feed_club,
    ok_post,
    post,
    upload,
)


async def _types(sm, user_id) -> list[str]:
    async with sm() as s:
        rows = await s.scalars(select(Notification.type).where(Notification.user_id == user_id))
        return list(rows.all())


async def _audit(sm, action) -> int:
    async with sm() as s:
        n = await s.scalar(
            select(func.count()).select_from(AuditLog).where(AuditLog.action == action)
        )
        return int(n or 0)


# ------------------------------------------------------------------ unit
def test_text_filter_with_and_without_diacritics():
    assert moderation.check("Đ.m").score == 0
    v = moderation.check("Chơi như cái lồn vậy")
    assert v.blocked and v.spans == [(9, 16)]
    assert moderation.check("choi nhu cai lon").blocked
    assert not moderation.check("Gọi 0901234567 để giữ sân").score  # club post: allowed
    v = moderation.check("Gọi 0901 234 567 để giữ sân", public=True)
    assert v.review and "phone" in v.labels
    assert moderation.check("xem https://smashclub.app/c/AB12CD", public=True).score == 0


def test_mentions_match_longest_display_name():
    import uuid

    a, b = uuid.uuid4(), uuid.uuid4()
    names = {a: "Tuấn", b: "Tuấn Kiệt"}
    assert mentioned_ids("Pha smash của @Tuấn Kiệt 🔥", names) == [b]
    assert set(mentioned_ids("@Tuấn và @Tuấn Kiệt", names)) == {a, b}
    assert mentioned_ids("email a@Tuấnx", names) == []


# ------------------------------------------------------------------ UC-09-01
async def test_feed_pinned_first_filter_and_access(client, sessionmaker):
    """KB1: pinned announcement first, then newest first. KB2: "Hỏi đáp" filter drops the
    pinned notice. KB3: non-member → 403 FEED_FORBIDDEN."""
    w = await feed_club(sessionmaker)
    c = w["club"]
    notice = await ok_post(client, w["cn"]["h"], c, type="announcement",
                           body="Giải nội bộ tháng 12: đăng ký trước 30/11.")  # fmt: skip
    r = await client.post(f"{API}/posts/{notice['id']}/pin", headers=w["cn"]["h"], json={})
    assert r.status_code == 200 and r.json()["pinned"] is True
    p1 = await ok_post(client, w["bp"]["h"], c, body="Pha smash của @Tuấn Kiệt 🔥")
    p2 = await ok_post(client, w["tk"]["h"], c, type="find_partner", body="Tối nay còn 1 slot!")
    p3 = await ok_post(client, w["vd"]["h"], c, type="qa", body="BG80 hay Nanogy 98?")
    r = await feed(client, w["tk"]["h"], c)
    assert r.status_code == 200
    ids = [x["id"] for x in r.json()["items"]]
    assert ids == [notice["id"], p3["id"], p2["id"], p1["id"]]
    first = r.json()["items"][0]
    assert first["author"]["role"] == "chairman" and first["author"]["role_label"] == "Chủ nhiệm"
    assert first["author"]["tier"] and first["can"]["pin"] is True  # TK is Ban chuyên môn
    r = await feed(client, w["tk"]["h"], c, type="qa")
    assert [x["id"] for x in r.json()["items"]] == [p3["id"]]
    r = await feed(client, w["pa"]["h"], c)
    assert r.status_code == 403 and r.json()["code"] == "FEED_FORBIDDEN"
    r = await feed(client, w["tk"]["h"], c, cursor="!!bad")
    assert r.status_code == 400 and r.json()["code"] == "INVALID_CURSOR"
    # cursor pagination: pinned only on the first page, no duplicates
    r = await feed(client, w["tk"]["h"], c, limit=2)
    page1 = [x["id"] for x in r.json()["items"]]
    assert page1 == [notice["id"], p3["id"], p2["id"]]
    r = await feed(client, w["tk"]["h"], c, limit=2, cursor=r.json()["next_cursor"])
    assert [x["id"] for x in r.json()["items"]] == [p1["id"]] and r.json()["next_cursor"] is None


async def test_blocked_authors_are_filtered_both_ways(client, sessionmaker):
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["bp"]["h"], w["club"])
    async with sessionmaker() as s:
        s.add(UserBlock(blocker_id=w["bp"]["id"], blocked_id=w["vd"]["id"]))
        await s.commit()
    r = await feed(client, w["vd"]["h"], w["club"])
    assert p["id"] not in [x["id"] for x in r.json()["items"]]
    assert (await client.get(f"{API}/posts/{p['id']}", headers=w["vd"]["h"])).status_code == 404
    r = await post(client, w["bp"]["h"], w["club"], tagged_user_ids=[w["vd"]["id"]])
    assert r.status_code == 422 and r.json()["code"] == "TAG_INVALID"


# ------------------------------------------------------------------ UC-09-02
async def test_post_rules_and_errors(client, sessionmaker):
    w = await feed_club(sessionmaker)
    c, h = w["club"], w["vd"]["h"]
    r = await post(client, h, c, type="announcement")
    assert r.status_code == 403 and r.json()["code"] == "POST_TYPE_FORBIDDEN"  # KB3
    r = await post(client, h, c, body="   ")
    assert r.status_code == 422 and r.json()["code"] == "POST_EMPTY"
    r = await post(client, h, c, body="x" * 1001)
    assert r.status_code == 422 and r.json()["code"] == "POST_BODY_TOO_LONG"
    imgs = [(await upload(client, h, c))["id"] for _ in range(11)]
    r = await post(client, h, c, media_ids=imgs)
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_TOO_MANY"  # KB4
    vid = await upload(client, h, c, MP4, mime="video/mp4", kind="video", duration_ms=9000)
    r = await post(client, h, c, media_ids=[imgs[0], vid["id"]])
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_MIXED_NOT_ALLOWED"
    r = await post(client, w["bp"]["h"], c, media_ids=[imgs[0]])
    assert r.status_code == 422 and r.json()["code"] == "MEDIA_INVALID"  # someone else's file
    pending = await upload(client, h, c, complete=False)
    r = await post(client, h, c, media_ids=[pending["media"]["id"]])
    assert r.status_code == 409 and r.json()["code"] == "MEDIA_NOT_READY"  # EC-02
    r = await post(client, h, c, tagged_user_ids=[w["pa"]["id"]])
    assert r.status_code == 422 and r.json()["code"] == "TAG_INVALID"
    r = await post(client, h, c, body="Đánh như cái lồn")
    assert r.status_code == 422 and r.json()["code"] == "CONTENT_BLOCKED"
    assert r.json()["details"]["spans"]
    r = await post(client, w["pa"]["h"], c)
    assert r.status_code == 403
    # 3 photos in order, visible and in the given order
    ok = await ok_post(client, h, c, body="3 ảnh", media_ids=imgs[:3])
    assert [m["id"] for m in ok["media"]] == imgs[:3] and ok["processing"] is False


async def test_match_tag_rules_and_tag_notification(client, sessionmaker):
    """KB1 (simplified): Bích Phương posts with the confirmed 18/11 match and tags Tuấn Kiệt."""
    w = await feed_club(sessionmaker)
    c = w["club"]
    m_ok = await confirmed_match(sessionmaker, c, [w["bp"], w["tk"]], [w["vd"], w["hn"]])
    m_live = await confirmed_match(
        sessionmaker, c, [w["bp"], w["tk"]], [w["vd"], w["hn"]], "finished"
    )
    m_other = await confirmed_match(sessionmaker, c, [w["cn"], w["tk"]], [w["vd"], w["hn"]])
    for mid in (m_live, m_other):
        r = await post(client, w["bp"]["h"], c, match_id=mid)
        assert r.status_code == 422 and r.json()["code"] == "MATCH_TAG_FORBIDDEN"
    p = await ok_post(client, w["bp"]["h"], c, match_id=m_ok, tagged_user_ids=[w["tk"]["id"]],
                      body="Pha smash khép lại game 3 của @Tuấn Kiệt và @Hải Nam")  # fmt: skip
    card = p["match"]
    assert card["score"] == "2–1" and card["games"] == ["21–18", "19–21", "21–15"]
    assert card["author_delta"] == 18 and [x["display_name"] for x in card["team_a"]] == [
        "Phương",
        "Kiệt",
    ]
    assert [t["display_name"] for t in p["tagged"]] == ["Kiệt"]
    await relay_outbox(sessionmaker)
    assert "post_tagged" in await _types(sessionmaker, w["tk"]["id"])
    assert "post_mentioned" in await _types(sessionmaker, w["hn"]["id"])
    assert not await _types(sessionmaker, w["bp"]["id"])


async def test_announcement_notify_members_and_daily_cap(client, sessionmaker):
    w = await feed_club(sessionmaker)
    for _ in range(3):
        await ok_post(client, w["cn"]["h"], w["club"], type="announcement", notify_members=True)
    r = await post(client, w["cn"]["h"], w["club"], type="announcement", notify_members=True)
    assert r.status_code == 429 and r.json()["code"] == "RATE_LIMITED"
    # notify on a non-announcement is ignored, not an error
    p = await ok_post(client, w["bp"]["h"], w["club"], notify_members=True)
    assert p["type"] == "moment"
    await relay_outbox(sessionmaker)
    assert (await _types(sessionmaker, w["vd"]["id"])).count("club_announcement") == 3


async def test_idempotent_create_and_hourly_limit(client, sessionmaker):
    w = await feed_club(sessionmaker)
    h = {**w["bp"]["h"], "Idempotency-Key": "same-key-1"}
    url = f"{API}/clubs/{w['club']}/posts"
    a = await client.post(url, headers=h, json={"body": "Một lần thôi"})
    b = await client.post(url, headers=h, json={"body": "Một lần thôi"})
    assert a.status_code == b.status_code == 201 and a.json()["id"] == b.json()["id"]
    for _ in range(9):
        await ok_post(client, w["bp"]["h"], w["club"])
    r = await post(client, w["bp"]["h"], w["club"])
    assert r.status_code == 429


async def test_public_post_phone_is_queued_for_review(client, sessionmaker):
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["tk"]["h"], w["club"], visibility="public",
                      body="Thiếu 1 người, gọi 0901 234 567")  # fmt: skip
    async with sessionmaker() as s:
        r = await s.scalar(select(Report).where(Report.target_id == p["id"]))
        assert r is not None and r.reason == "auto" and r.reporter_id is None


# ------------------------------------------------------------------ public feed (A5)
async def test_public_feed_and_outsider_access(client, sessionmaker):
    w = await feed_club(sessionmaker)
    pub = await ok_post(client, w["bp"]["h"], w["club"], visibility="public", body="Công khai")
    priv = await ok_post(client, w["bp"]["h"], w["club"], body="Chỉ thành viên")
    r = await client.get(f"{API}/feed/public", headers=w["pa"]["h"])
    ids = [x["id"] for x in r.json()["items"]]
    assert pub["id"] in ids and priv["id"] not in ids
    item = next(x for x in r.json()["items"] if x["id"] == pub["id"])
    assert item["can"]["react"] is False and item["can"]["comment"] is False
    r = await client.get(f"{API}/feed/public", headers=w["pa"]["h"], params={"club_id": w["club"]})
    assert [x["id"] for x in r.json()["items"]] == [pub["id"]]
    assert (await client.get(f"{API}/posts/{pub['id']}", headers=w["pa"]["h"])).status_code == 200
    r = await client.get(f"{API}/posts/{priv['id']}", headers=w["pa"]["h"])
    assert r.status_code == 403 and r.json()["code"] == "FEED_FORBIDDEN"
    r = await _react(client, w["pa"]["h"], pub["id"], "like")
    assert r.status_code == 403
    r = await client.post(
        f"{API}/posts/{pub['id']}/comments", headers=w["pa"]["h"], json={"body": "hi"}
    )
    assert r.status_code == 403


# ------------------------------------------------------------------ UC-09-03
async def _react(client, h, target_id, kind, target_type="post"):
    return await client.put(
        f"{API}/reactions",
        headers=h,
        json={"target_type": target_type, "target_id": target_id, "kind": kind},
    )


async def test_reactions_switch_remove_and_list(client, sessionmaker):
    """KB1/KB2 at small scale: adding counts once, switching kind keeps the total."""
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["bp"]["h"], w["club"])
    assert (await _react(client, w["tk"]["h"], p["id"], "like")).json()["reaction_count"] == 1
    r = await _react(client, w["hn"]["h"], p["id"], "fire")
    assert r.json()["reaction_count"] == 2 and r.json()["reactions"]["fire"] == 1
    r = await _react(client, w["hn"]["h"], p["id"], "haha")
    j = r.json()
    assert j["reaction_count"] == 2 and j["reactions"]["fire"] == 0 and j["reactions"]["haha"] == 1
    assert j["my_reaction"] == "haha"
    r = await _react(client, w["hn"]["h"], p["id"], "love")
    assert r.status_code == 422 and r.json()["code"] == "REACTION_KIND_INVALID"
    r = await client.get(f"{API}/posts/{p['id']}/reactions", headers=w["vd"]["h"])
    assert r.json()["total"] == 2 and {x["kind"] for x in r.json()["items"]} == {"like", "haha"}
    r = await client.get(
        f"{API}/posts/{p['id']}/reactions", headers=w["vd"]["h"], params={"kind": "like"}
    )
    assert [x["user"]["display_name"] for x in r.json()["items"]] == ["Kiệt"]
    r = await client.delete(f"{API}/reactions", headers=w["hn"]["h"],
                            params={"target_type": "post", "target_id": p["id"]})  # fmt: skip
    assert r.json()["reaction_count"] == 1 and r.json()["my_reaction"] is None
    async with sessionmaker() as s:
        assert (await s.get(Post, p["id"])).reaction_count == 1  # cache = rows
    got = (await client.get(f"{API}/posts/{p['id']}", headers=w["bp"]["h"])).json()
    assert got["reaction_count"] == 1 and got["reactions"]["like"] == 1
    await relay_outbox(sessionmaker)
    types = await _types(sessionmaker, w["bp"]["id"])
    assert types.count("post_reacted") == 1  # collapsed while unread


async def test_reaction_on_hidden_post_404(client, sessionmaker):
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["bp"]["h"], w["club"])
    await client.post(
        f"{API}/posts/{p['id']}/hide", headers=w["cn"]["h"], json={"reason_code": "spam"}
    )
    r = await _react(client, w["vd"]["h"], p["id"], "like")
    assert r.status_code == 404 and r.json()["code"] == "POST_NOT_FOUND"


# ------------------------------------------------------------------ UC-09-04
async def _comment(client, h, post_id, body, parent_id=None):
    payload = {"body": body} | ({"parent_id": parent_id} if parent_id else {})
    return await client.post(f"{API}/posts/{post_id}/comments", headers=h, json=payload)


async def test_comments_two_levels_counts_and_listing(client, sessionmaker):
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["bp"]["h"], w["club"])
    root = (await _comment(client, w["tk"]["h"], p["id"], "Cảm ơn chị quay lại!")).json()
    reply = await _comment(client, w["bp"]["h"], p["id"], "Tối nay giữ phong độ nha.", root["id"])
    assert reply.status_code == 201 and reply.json()["parent_id"] == root["id"]  # KB1
    assert reply.json()["is_post_author"] is True
    # KB2: replying to a reply attaches to the root with "@Bích Phương"
    r = await _comment(client, w["vd"]["h"], p["id"], "Đồng ý!", reply.json()["id"])
    assert r.status_code == 201
    assert r.json()["parent_id"] == root["id"] and r.json()["body"].startswith("@Phương")
    await _comment(client, w["hn"]["h"], p["id"], "Reply thứ 3", root["id"])
    other = (await _comment(client, w["hn"]["h"], p["id"], "Tối nay sân 3 & 4 tái đấu")).json()
    async with sessionmaker() as s:
        assert (await s.get(Post, p["id"])).comment_count == 5
    r = await client.get(f"{API}/posts/{p['id']}/comments", headers=w["cn"]["h"])
    items = r.json()["items"]
    assert r.json()["total"] == 5
    assert items[0]["id"] == root["id"]  # "Nổi bật": the one with replies
    assert len(items[0]["replies"]) == 2 and items[0]["more_replies"] == 1
    r = await client.get(
        f"{API}/posts/{p['id']}/comments", headers=w["cn"]["h"], params={"sort": "new"}
    )
    assert r.json()["items"][0]["id"] == other["id"]
    r = await client.get(f"{API}/comments/{root['id']}/replies", headers=w["cn"]["h"])
    assert len(r.json()["items"]) == 3
    # errors
    r = await _comment(client, w["vd"]["h"], p["id"], "x" * 501)
    assert r.status_code == 422 and r.json()["code"] == "COMMENT_BODY_INVALID"
    p2 = await ok_post(client, w["bp"]["h"], w["club"], allow_comments=False)
    r = await _comment(client, w["vd"]["h"], p2["id"], "hello")
    assert r.status_code == 403 and r.json()["code"] == "COMMENTS_DISABLED"  # KB3
    p3 = await ok_post(client, w["bp"]["h"], w["club"])
    r = await _comment(client, w["vd"]["h"], p3["id"], "lạc bài", root["id"])
    assert r.status_code == 422 and r.json()["code"] == "COMMENT_PARENT_INVALID"
    await relay_outbox(sessionmaker)
    assert "post_commented" in await _types(sessionmaker, w["bp"]["id"])
    assert "comment_replied" in await _types(sessionmaker, w["tk"]["id"])


async def test_comment_edit_delete_hide_and_reaction(client, sessionmaker):
    w = await feed_club(sessionmaker)
    p = await ok_post(client, w["bp"]["h"], w["club"])
    root = (await _comment(client, w["tk"]["h"], p["id"], "Gốc")).json()
    rep = (await _comment(client, w["vd"]["h"], p["id"], "Trả lời", root["id"])).json()
    r = await client.patch(f"{API}/comments/{root['id']}", headers=w["vd"]["h"], json={"body": "x"})
    assert r.status_code == 403
    r = await client.patch(
        f"{API}/comments/{root['id']}", headers=w["tk"]["h"], json={"body": "Gốc (sửa)"}
    )
    assert r.json()["edited"] is True and r.json()["body"] == "Gốc (sửa)"
    r = await _react(client, w["hn"]["h"], root["id"], "like", "comment")
    assert r.status_code == 200 and r.json()["reaction_count"] == 1
    # delete a root that has replies: placeholder stays, count drops
    assert (
        await client.delete(f"{API}/comments/{root['id']}", headers=w["tk"]["h"])
    ).status_code == 204
    r = await client.get(f"{API}/posts/{p['id']}/comments", headers=w["hn"]["h"])
    it = r.json()["items"][0]
    assert it["deleted"] is True and it["body"] is None and len(it["replies"]) == 1
    assert r.json()["total"] == 1
    # moderation: chairman hides the reply (reason required), others no longer read it
    r = await client.post(f"{API}/comments/{rep['id']}/hide", headers=w["cn"]["h"], json={})
    assert r.status_code == 422 and r.json()["code"] == "REASON_REQUIRED"
    r = await client.post(
        f"{API}/comments/{rep['id']}/hide", headers=w["tk"]["h"], json={"reason_code": "spam"}
    )
    assert r.status_code == 403
    r = await client.post(
        f"{API}/comments/{rep['id']}/hide", headers=w["cn"]["h"], json={"reason_code": "spam"}
    )
    assert r.status_code == 200 and r.json()["hidden"] is True
    assert await _audit(sessionmaker, "comment.hide") == 1
    r = await client.get(f"{API}/comments/{root['id']}/replies", headers=w["hn"]["h"])
    assert r.json()["items"] == []
    # chairman deletes someone else's comment → audit
    c2 = (await _comment(client, w["hn"]["h"], p["id"], "Bình luận khác")).json()
    assert (
        await client.delete(f"{API}/comments/{c2['id']}", headers=w["vd"]["h"])
    ).status_code == 403
    assert (
        await client.delete(f"{API}/comments/{c2['id']}", headers=w["cn"]["h"])
    ).status_code == 204
    assert await _audit(sessionmaker, "comment.delete") == 1


# ------------------------------------------------------------------ UC-09-05
async def test_pin_limit_hidden_and_expiry(client, sessionmaker):
    w = await feed_club(sessionmaker)
    c = w["club"]
    posts = [await ok_post(client, w["bp"]["h"], c) for _ in range(4)]
    r = await client.post(f"{API}/posts/{posts[0]['id']}/pin", headers=w["vd"]["h"], json={})
    assert r.status_code == 403
    soon = (utcnow() + timedelta(hours=1)).isoformat()
    for p in posts[:3]:
        r = await client.post(
            f"{API}/posts/{p['id']}/pin", headers=w["tk"]["h"], json={"pinned_until": soon}
        )
        assert r.status_code == 200
    r = await client.post(f"{API}/posts/{posts[3]['id']}/pin", headers=w["tk"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "PIN_LIMIT_REACHED"  # KB1
    assert r.json()["details"]["oldest_pinned_id"] == posts[0]["id"]
    assert await _audit(sessionmaker, "post.pin") == 3
    r = await client.delete(f"{API}/posts/{posts[2]['id']}/pin", headers=w["tk"]["h"])
    assert r.json()["pinned"] is False
    await client.post(
        f"{API}/posts/{posts[3]['id']}/hide", headers=w["cn"]["h"], json={"reason_code": "spam"}
    )
    r = await client.post(f"{API}/posts/{posts[3]['id']}/pin", headers=w["tk"]["h"])
    assert r.status_code == 409 and r.json()["code"] == "POST_HIDDEN"
    # KB2: pinned_until passed → the job unpins
    async with sessionmaker() as s:
        await s.execute(
            update(Post)
            .where(Post.pinned.is_(True))
            .values(pinned_until=utcnow() - timedelta(minutes=1))
        )
        await s.commit()
    assert await unpin_expired(sessionmaker) == 2
    await relay_outbox(sessionmaker)
    assert "post_pinned" in await _types(sessionmaker, w["bp"]["id"])


# ------------------------------------------------------------------ UC-09-06
async def test_edit_delete_hide_unhide(client, sessionmaker):
    w = await feed_club(sessionmaker)
    c = w["club"]
    img = await upload(client, w["bp"]["h"], c)
    p = await ok_post(client, w["bp"]["h"], c, body="Bản đầu", media_ids=[img["id"]])
    r = await client.patch(f"{API}/posts/{p['id']}", headers=w["vd"]["h"], json={"body": "x"})
    assert r.status_code == 403 and r.json()["code"] == "PERMISSION_DENIED"
    r = await client.patch(f"{API}/posts/{p['id']}", headers=w["bp"]["h"],
                           json={"body": "Bản sửa", "allow_comments": False})  # fmt: skip
    j = r.json()
    assert j["edited_at"] and j["body"] == "Bản sửa" and j["allow_comments"] is False  # KB2
    assert [m["id"] for m in j["media"]] == [img["id"]]
    # KB1: hide with a reason → gone for others, author still sees it, audit + notification
    r = await client.post(f"{API}/posts/{p['id']}/hide", headers=w["cn"]["h"], json={})
    assert r.status_code == 422 and r.json()["code"] == "REASON_REQUIRED"
    r = await client.post(
        f"{API}/posts/{p['id']}/hide", headers=w["tk"]["h"], json={"reason_code": "spam"}
    )
    assert r.status_code == 403
    r = await client.post(
        f"{API}/posts/{p['id']}/hide", headers=w["cn"]["h"], json={"reason_code": "spam"}
    )
    assert r.status_code == 200 and r.json()["status"] == "hidden"
    assert p["id"] not in [x["id"] for x in (await feed(client, w["vd"]["h"], c)).json()["items"]]
    mine = (await feed(client, w["bp"]["h"], c)).json()["items"]
    assert mine[0]["id"] == p["id"] and mine[0]["hidden_reason"] == "spam"
    assert await _audit(sessionmaker, "post.hide") == 1
    await relay_outbox(sessionmaker)
    assert "post_hidden" in await _types(sessionmaker, w["bp"]["id"])
    r = await client.post(f"{API}/posts/{p['id']}/unhide", headers=w["cn"]["h"])
    assert r.json()["status"] == "published" and await _audit(sessionmaker, "post.unhide") == 1
    # delete: other member no, chairman yes (audited), then 404
    assert (await client.delete(f"{API}/posts/{p['id']}", headers=w["vd"]["h"])).status_code == 403
    assert (await client.delete(f"{API}/posts/{p['id']}", headers=w["cn"]["h"])).status_code == 204
    assert await _audit(sessionmaker, "post.delete") == 1
    r = await client.get(f"{API}/posts/{p['id']}", headers=w["bp"]["h"])
    assert r.status_code == 404 and r.json()["code"] == "POST_NOT_FOUND"
    own = await ok_post(client, w["vd"]["h"], c)
    assert (
        await client.delete(f"{API}/posts/{own['id']}", headers=w["vd"]["h"])
    ).status_code == 204


# ------------------------------------------------------------------ UC-09-07
async def _report(client, h, target_id, reason="spam", target_type="post"):
    return await client.post(
        f"{API}/reports",
        headers=h,
        json={"target_type": target_type, "target_id": target_id, "reason": reason},
    )


async def test_reports_duplicate_self_autohide_and_resolve(client, sessionmaker):
    w = await feed_club(sessionmaker)
    c = w["club"]
    p = await ok_post(client, w["bp"]["h"], c)
    r = await _report(client, w["bp"]["h"], p["id"])
    assert r.status_code == 422 and r.json()["code"] == "REPORT_SELF"
    r = await _report(client, w["vd"]["h"], p["id"])
    assert r.status_code == 201 and r.json()["suggest_block_user_id"] == w["bp"]["id"]
    assert r.json()["target"]["report_count"] == 0  # BR-09-25
    r = await _report(client, w["vd"]["h"], p["id"])
    assert r.status_code == 409 and r.json()["code"] == "REPORT_DUPLICATE"  # KB2
    await _report(client, w["hn"]["h"], p["id"])
    async with sessionmaker() as s:
        assert (await s.get(Post, p["id"])).status == "published"
    await _report(client, w["tk"]["h"], p["id"], "harassment")  # KB1: 3rd → auto-hide
    async with sessionmaker() as s:
        got = await s.get(Post, p["id"])
        assert got.status == "hidden" and got.auto_hidden
    await relay_outbox(sessionmaker)
    assert "report_received" in await _types(sessionmaker, w["cn"]["id"])
    # queue: chairman only
    r = await client.get(f"{API}/clubs/{c}/reports", headers=w["tk"]["h"])
    assert r.status_code == 403
    r = await client.get(f"{API}/clubs/{c}/reports", headers=w["cn"]["h"])
    items = r.json()["items"]
    assert len(items) == 3 and items[0]["target"]["report_count"] == 3
    assert items[0]["target"]["auto_hidden"] is True and "reporter" not in items[0]
    # "Giữ nguyên" → all three dismissed, post back
    r = await client.post(
        f"{API}/reports/{items[0]['id']}/resolve", headers=w["cn"]["h"], json={"action": "dismiss"}
    )
    assert r.status_code == 200 and r.json()["status"] == "dismissed"
    async with sessionmaker() as s:
        assert (await s.get(Post, p["id"])).status == "published"
        n = await s.scalar(
            select(func.count()).select_from(Report).where(Report.status == "dismissed")
        )
        assert n == 3
    r = await client.post(
        f"{API}/reports/{items[1]['id']}/resolve", headers=w["cn"]["h"], json={"action": "hide"}
    )
    assert r.status_code == 409 and r.json()["code"] == "REPORT_ALREADY_RESOLVED"
    # a comment report resolved with "Ẩn"
    cm = (await _comment(client, w["hn"]["h"], p["id"], "Bình luận xấu")).json()
    rep = (await _report(client, w["vd"]["h"], cm["id"], target_type="comment")).json()
    r = await client.post(
        f"{API}/reports/{rep['id']}/resolve", headers=w["cn"]["h"], json={"action": "hide"}
    )
    assert r.json()["status"] == "actioned" and r.json()["target"]["status"] == "hidden"
    async with sessionmaker() as s:
        assert (await s.get(Comment, cm["id"])).status == "hidden"
    # outsiders cannot report club-only posts they cannot see
    r = await _report(client, w["pa"]["h"], p["id"])
    assert r.status_code == 403


async def test_daily_report_limit(client, sessionmaker):
    w = await feed_club(sessionmaker)
    posts = [await ok_post(client, w["bp"]["h"], w["club"]) for _ in range(5)]
    posts += [await ok_post(client, w["hn"]["h"], w["club"]) for _ in range(5)]
    posts += [await ok_post(client, w["tk"]["h"], w["club"]) for _ in range(5)]
    posts += [await ok_post(client, w["cn"]["h"], w["club"]) for _ in range(6)]
    for p in posts[:20]:
        assert (await _report(client, w["vd"]["h"], p["id"])).status_code == 201
    r = await _report(client, w["vd"]["h"], posts[20]["id"])
    assert r.status_code == 429
