from fastapi.testclient import TestClient

from src.main import app

client = TestClient(app)


def test_health():
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_shorten_and_redirect(table):
    url = "https://example.org/page"
    response = client.post("/shorten", json={"url": url})
    assert response.status_code == 200
    short_id = response.json()["short"]
    table.put_item.assert_called_once_with(Item={"id": short_id, "url": url})

    table.get_item.return_value = {"Item": table.put_item.call_args.kwargs["Item"]}
    redirect = client.get(f"/{short_id}", follow_redirects=False)
    assert redirect.status_code == 307
    assert redirect.headers["location"] == url


def test_missing_url(table):
    assert client.post("/shorten", json={}).status_code == 400
    table.put_item.assert_not_called()


def test_unknown_link(table):
    table.get_item.return_value = {}
    assert client.get("/unknown").status_code == 404


def test_home_and_assets(table):
    page = client.get("/")
    assert page.status_code == 200
    assert "Shorten" in page.text
    for asset in ("app.js", "style.css", "snip.svg"):
        assert client.get("/static/" + asset).status_code == 200
    table.get_item.assert_not_called()


def test_reject_invalid_links(table):
    for url in [
        "javascript:alert(1)",
        "data:text/html,hi",
        "https://user:pass@example.org",
        4,
    ]:
        assert client.post("/shorten", json={"url": url}).status_code == 400
    table.put_item.assert_not_called()
