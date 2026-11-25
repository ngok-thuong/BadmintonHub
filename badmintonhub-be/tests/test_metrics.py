from app.core.config import settings


async def test_metrics_exposes_route_template_not_raw_path(client):
    await client.get("/health")
    await client.get("/api/v1/clubs/00000000-0000-0000-0000-000000000001")
    r = await client.get("/metrics")
    assert r.status_code == 200
    assert "bh_http_requests_total" in r.text
    assert 'route="/clubs/{club_id}"' in r.text
    assert "00000000-0000-0000-0000-000000000001" not in r.text
    assert "bh_ws_connections" in r.text
    assert "process_start_time_seconds" in r.text  # restart alert + memory panel


async def test_metrics_requires_token_when_configured(client, monkeypatch):
    monkeypatch.setattr(settings, "metrics_token", "s3cret")
    assert (await client.get("/metrics")).status_code == 401
    assert (
        await client.get("/metrics", headers={"Authorization": "Bearer nope"})
    ).status_code == 401
    ok = await client.get("/metrics", headers={"Authorization": "Bearer s3cret"})
    assert ok.status_code == 200


async def test_metrics_hidden_in_production_without_token(client, monkeypatch):
    monkeypatch.setattr(settings, "environment", "production")
    assert (await client.get("/metrics")).status_code == 404
