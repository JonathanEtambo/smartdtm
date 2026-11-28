from flask_app import create_app


def test_pythonanywhere_health(monkeypatch):
    monkeypatch.setenv("APP_ENV", "development")
    client = create_app().test_client()
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    assert response.json["framework"] == "flask"
    assert response.json["websocket"] is False


def test_start_poll_and_stop(monkeypatch):
    monkeypatch.setenv("APP_ENV", "development")
    client = create_app().test_client()
    body = {"channel_id": "rtnc", "target_languages": ["fr", "en"]}
    assert client.post("/api/v1/subtitles/start", json=body).status_code == 200
    response = client.get("/api/v1/subtitles/poll/rtnc?after=0")
    assert response.status_code == 200
    assert response.json["segment"]["texts"] == {"fr": "Bienvenue sur CHBP", "en": None}
    assert client.post("/api/v1/subtitles/stop", json={"channel_id": "rtnc"}).status_code == 200


def test_production_requires_token(monkeypatch):
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("CHBP_API_TOKEN", "a-secure-test-token")
    client = create_app().test_client()
    body = {"channel_id": "rtnc"}
    assert client.post("/api/v1/subtitles/start", json=body).status_code == 401
    response = client.post(
        "/api/v1/subtitles/start",
        json=body,
        headers={"Authorization": "Bearer a-secure-test-token"},
    )
    assert response.status_code == 200
