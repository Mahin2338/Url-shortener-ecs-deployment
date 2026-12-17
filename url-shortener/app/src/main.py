import hashlib
import time
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from pydantic import HttpUrl, ValidationError

from .ddb import get_mapping, put_mapping

app = FastAPI(title="Snip")
static = Path(__file__).parent / "static"
app.mount("/static", StaticFiles(directory=static), name="static")


@app.get("/", include_in_schema=False)
def home():
    return FileResponse(static / "index.html", headers={"Cache-Control": "no-cache"})


def check_url(url):
    try:
        parsed = HttpUrl(url)
    except ValidationError:
        raise HTTPException(400, "Enter a valid HTTP or HTTPS URL.") from None
    if (
        parsed.username
        or parsed.password
        or "\\" in url
        or any(c.isspace() for c in url)
    ):
        raise HTTPException(
            400, "Remove credentials, spaces or backslashes from the URL."
        )
    if not url.lower().startswith(("https://", "http://")):
        raise HTTPException(400, "Include https:// or http:// in the URL.")


@app.get("/healthz")
def health():
    return {"status": "ok", "ts": int(time.time())}


@app.post("/shorten")
async def shorten(req: Request):
    try:
        body = await req.json()
    except ValueError:
        raise HTTPException(400, "Expected JSON.") from None
    url = body.get("url") if isinstance(body, dict) else None
    if not isinstance(url, str) or not url:
        raise HTTPException(400, "url required")
    check_url(url)
    short = hashlib.sha256(url.encode()).hexdigest()[:8]
    put_mapping(short, url)
    return {"short": short, "url": url}


@app.get("/{short_id}")
def resolve(short_id: str):
    item = get_mapping(short_id)
    if not item:
        raise HTTPException(404, "not found")
    check_url(item["url"])
    return RedirectResponse(item["url"])
