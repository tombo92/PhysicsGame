"""
Bob — a physics game module.

Self-contained git submodule: router + template + static assets.
Repository: https://github.com/tombo92/PhysicsGame

Mounted by the homeserver at ``modules/physics/``; the game registry
autodiscovers any ``modules/<name>/router.py`` and includes its router.

Directory structure:
  modules/physics/
    router.py         ← this file
    __init__.py
    templates/bob.html          the original JS intro (/game/bob/intro)
    static/bob.css, bob.js
    web/                        Godot web export of the game (/game/bob)
    godot/                      the Godot project the export is built from
    VERSION

Routes:
  /game/bob                 the Godot game (falls back to the intro if the
                            web export is missing)
  /game/bob/intro           the original "Meet Bob" intro
  /game/bob/static/<file>   intro assets
  /game/bob/play/<file>     Godot web export assets
  /game/bob/api/health      asset check

The game page needs WebAssembly, so the gateway must send it a CSP whose
script-src contains 'wasm-unsafe-eval'. Every other page keeps the strict
policy. See the homeserver's security headers and nginx config.
"""

from __future__ import annotations

import gzip
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse, Response

router = APIRouter(prefix="/game", tags=["games"])

_MODULE_DIR = Path(__file__).resolve().parent
_TEMPLATES_DIR = _MODULE_DIR / "templates"
_STATIC_DIR = _MODULE_DIR / "static"
_VERSION_FILE = _MODULE_DIR / "VERSION"
_WEB_DIR = _MODULE_DIR / "web"
_GAME_HTML = _WEB_DIR / "bob.html"
# Relative asset URLs in Godot's page resolve against this.
_PLAY_BASE = "/game/bob/play/"

_MIME_MAP = {
    ".css": "text/css",
    ".js": "application/javascript",
    ".svg": "image/svg+xml",
    ".png": "image/png",
    ".webp": "image/webp",
}


def _version() -> str:
    try:
        return _VERSION_FILE.read_text(encoding="utf-8").strip()
    except OSError:
        return "0.0.0"


# Godot web export assets. Anything else in web/ is never served.
_PLAY_MIME = {
    ".js": "application/javascript",
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".png": "image/png",
}


@router.get("/bob", response_class=HTMLResponse)
async def bob_page():
    """The Godot game, or the intro while no web export is present."""
    if not _GAME_HTML.is_file():
        return await bob_intro()
    html = _GAME_HTML.read_text(encoding="utf-8")
    # Godot's page loads bob.js, bob.wasm and bob.pck by relative URL.
    html = html.replace("<head>", f'<head>\n<base href="{_PLAY_BASE}">', 1)
    return HTMLResponse(content=html, headers={"Cache-Control": "no-cache"})


@router.get("/bob/intro", response_class=HTMLResponse)
async def bob_intro():
    """The original JS intro: position and velocity in 1D."""
    html = (_TEMPLATES_DIR / "bob.html").read_text(encoding="utf-8")
    return HTMLResponse(content=html.replace("{{VERSION}}", _version()))


@router.get("/bob/play/{filename}")
async def bob_play_asset(filename: str, request: Request):
    """Serve the Godot web export.

    bob.wasm is stored as bob.wasm.gz and sent with Content-Encoding: gzip
    (every browser that runs WebAssembly accepts it), so the Pi ships about
    9.5 MB instead of 32 MB. Assets are revalidated with an ETag rather
    than cached blindly, so a new deploy is picked up on the next visit
    while an unchanged engine costs a 304.
    """
    if "/" in filename or "\\" in filename or filename.startswith("."):
        raise HTTPException(status_code=404)
    media_type = _PLAY_MIME.get(Path(filename).suffix.lower())
    if media_type is None:
        raise HTTPException(status_code=404)

    gzipped = filename.endswith(".wasm")
    path = (_WEB_DIR / (filename + ".gz" if gzipped else filename)).resolve()
    if not path.is_file() or _WEB_DIR.resolve() not in path.parents:
        raise HTTPException(status_code=404)

    st = path.stat()
    etag = f'"{st.st_size:x}-{int(st.st_mtime_ns):x}"'
    headers = {"Cache-Control": "no-cache", "ETag": etag}
    if request.headers.get("if-none-match") == etag:
        return Response(status_code=304, headers=headers)

    if gzipped:
        headers["Vary"] = "Accept-Encoding"
        if "gzip" not in request.headers.get("accept-encoding", "").lower():
            return Response(content=gzip.decompress(path.read_bytes()),
                            media_type=media_type, headers=headers)
        headers["Content-Encoding"] = "gzip"
    return FileResponse(path, media_type=media_type, headers=headers)


@router.get("/bob/static/{filename}")
async def bob_static(filename: str):
    """Serve the module's own CSS/JS.

    The submodule lives outside server/static, so it needs its own tiny
    static route rather than the gateway's StaticFiles mount.
    """
    # Reject traversal and nested paths outright — only flat names are served.
    if "/" in filename or "\\" in filename or filename.startswith("."):
        raise HTTPException(status_code=404)

    path = (_STATIC_DIR / filename).resolve()
    if not path.is_file() or _STATIC_DIR.resolve() not in path.parents:
        raise HTTPException(status_code=404)

    media_type = _MIME_MAP.get(path.suffix.lower())
    if media_type is None:
        raise HTTPException(status_code=404)

    return Response(
        content=path.read_bytes(),
        media_type=media_type,
        headers={"Cache-Control": "public, max-age=3600"},
    )


def health() -> dict:
    """Hook read by the gateway's arcade hub.

    Reports ``coming-soon`` rather than ``ok`` so the hub can label the
    card honestly: the game is playable, but it is an early MVP.
    """
    missing = _missing_assets()
    return {
        "ok": not missing,
        "status": "coming-soon" if not missing else "error",
        "detail": None if not missing else f"missing assets: {', '.join(missing)}",
    }


def _missing_assets() -> list[str]:
    return [
        str(p.relative_to(_MODULE_DIR))
        for p in (_TEMPLATES_DIR / "bob.html",
                  _STATIC_DIR / "bob.css",
                  _STATIC_DIR / "bob.js",
                  _GAME_HTML,
                  _WEB_DIR / "bob.js",
                  _WEB_DIR / "bob.wasm.gz",
                  _WEB_DIR / "bob.pck")
        if not p.is_file()
    ]


@router.get("/bob/api/health")
async def bob_health():
    """Reports whether the module's own assets are present."""
    missing = _missing_assets()
    return {
        "ok": not missing,
        "version": _version(),
        "status": "coming-soon",
        "missing": missing,
    }
