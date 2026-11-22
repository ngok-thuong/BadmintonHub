"""F07 core: venue catalogue (PostGIS distance search, text search, detail with courts)."""

from tests.test_sessions_helpers import (
    KY_HOA,
    RACH_MIEU,
    TAN_PHONG,
    THAN_SON,
    fast_user,
    seed_venues,
)


async def test_near_orders_by_distance_and_filters_radius(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker, "Tuấn Kiệt")
    # a point in Q7 right next to Tân Phong
    r = await client.get(
        "/api/v1/venues", headers=u["h"], params={"near": "10.7380,106.7215", "radius_m": 50000}
    )
    assert r.status_code == 200, r.text
    items = r.json()["items"]
    assert [i["id"] for i in items][0] == TAN_PHONG
    d = [i["distance_m"] for i in items]
    assert d == sorted(d) and d[0] < 1000 and len(items) == 4
    assert items[0]["court_count"] == 6 and items[0]["price_peak"] == 120_000
    assert abs(items[0]["lat"] - 10.7380) < 1e-6 and abs(items[0]["lng"] - 106.7192) < 1e-6
    # default 10 km radius keeps everything in central HCMC; 1 km only Tân Phong
    r = await client.get(
        "/api/v1/venues", headers=u["h"], params={"near": "10.7380,106.7215", "radius_m": 1000}
    )
    assert [i["id"] for i in r.json()["items"]] == [TAN_PHONG]
    r = await client.get(
        "/api/v1/venues", headers=u["h"], params={"near": "10.7380,106.7215", "radius_m": 60000}
    )
    assert r.status_code == 422 and r.json()["code"] == "RADIUS_TOO_LARGE"
    r = await client.get("/api/v1/venues", headers=u["h"], params={"near": "abc"})
    assert r.status_code == 422


async def test_cursor_pagination_near_and_by_name(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker, "Tuấn Kiệt")
    seen: list[str] = []
    cursor = None
    while True:
        params = {"near": "10.7380,106.7215", "radius_m": 50000, "limit": 3}
        if cursor:
            params["cursor"] = cursor
        j = (await client.get("/api/v1/venues", headers=u["h"], params=params)).json()
        seen += [i["id"] for i in j["items"]]
        cursor = j["next_cursor"]
        if not cursor:
            break
    assert len(seen) == 4 and len(set(seen)) == 4 and seen[0] == TAN_PHONG
    j = (await client.get("/api/v1/venues", headers=u["h"], params={"limit": 2})).json()
    j2 = (
        await client.get(
            "/api/v1/venues", headers=u["h"], params={"limit": 2, "cursor": j["next_cursor"]}
        )
    ).json()
    names = [i["name"] for i in j["items"] + j2["items"]]
    assert names == sorted(names) and j2["next_cursor"] is None
    assert {i["id"] for i in j["items"] + j2["items"]} == {TAN_PHONG, THAN_SON, RACH_MIEU, KY_HOA}


async def test_text_search_and_detail(client, sessionmaker):
    await seed_venues(sessionmaker)
    u = await fast_user(sessionmaker, "Tuấn Kiệt")
    j = (await client.get("/api/v1/venues", headers=u["h"], params={"q": "kỳ hòa"})).json()
    assert [i["id"] for i in j["items"]] == [KY_HOA]
    r = await client.get(f"/api/v1/venues/{TAN_PHONG}", headers=u["h"])
    assert r.status_code == 200
    d = r.json()
    assert [c["name"] for c in d["courts"]] == [f"Sân {n}" for n in range(1, 7)]
    assert d["open_hours"]["peak"] == ["17:00", "22:00"] and d["distance_m"] is None
    r = await client.get("/api/v1/venues/0193a000-0000-7000-8000-0000000000ff", headers=u["h"])
    assert r.status_code == 404 and r.json()["code"] == "VENUE_NOT_FOUND"
    assert (await client.get("/api/v1/venues")).status_code == 401
