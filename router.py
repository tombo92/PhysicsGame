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
                            web export is missing); ?engine=3d runs it on
                            the 3D engine build (web/3d/)
  /game/bob/intro           the original "Meet Bob" intro
  /game/bob/static/<file>   intro assets
  /game/bob/play/<file>     Godot web export assets (revalidated)
  /game/bob/play/v/<tag>/<file>  the same, under a content tag the game
                            page uses; cached for a year
  /game/bob/api/health      asset check

The game page needs WebAssembly, so the gateway must send it a CSP whose
script-src contains 'wasm-unsafe-eval'. Every other page keeps the strict
policy. See the homeserver's security headers and nginx config.
"""

from __future__ import annotations

import gzip
import hashlib
import json
import re
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse, Response

try:
    from server import module_api  # the gateway's public module interface (ADR-032)
except ImportError:  # run standalone (tests/web/smoke.py): no gateway, no admin
    module_api = None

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
    # Chapter music (music_<chapter>.ogg), fetched by the game after the
    # first tap. Already compressed, so served as stored.
    ".ogg": "audio/ogg",
}

# Pre-compressed copies written by godot/tools/export_web.sh, best first.
# bob.wasm exists only compressed; everything else also as plain file.
_ENCODINGS = (("br", ".br"), ("gzip", ".gz"))

# Two engines can run the same bob.pck (see Homeserver ADR-017):
#   "2d" (default, web/)    slim, for the 1D/2D game: loads in ~3 MB
#   "3d"  (web/3d/)         with 3D rendering and physics, for 3D chapters;
#                           the game opens it with  /game/bob?engine=3d
# Only bob.js and bob.wasm differ; the audio worklets and the pack are
# shared. A page runs one engine for its whole life, so a 3D chapter starts
# by navigating to the 3D URL (progress is in IndexedDB and carries over).
_ENGINE_DIRS = {"2d": _WEB_DIR, "3d": _WEB_DIR / "3d"}
_VARIANT_FILES = ("bob.js", "bob.wasm")  # taken from the engine's own dir
_SHARED_ENGINE_FILES = ("bob.audio.worklet.js", "bob.audio.position.worklet.js")
_PACK_FILES = ("bob.pck",)
_IMMUTABLE = "public, max-age=31536000, immutable"

# Files that change together get one content tag. The page asks for them
# under /game/bob/play/v/<tag>/<file>, which may be cached for a year:
# a new build means a new tag and so a new URL. The engine only changes
# with the Godot version or engine/*.py; the pack changes with every game
# update, so it has its own tag.
_tag_cache: dict[tuple, str] = {}


def _variants(filename: str, directory: Path = _WEB_DIR) -> list[Path]:
    """Every stored copy of an export file: plain, .br and .gz."""
    return [p for p in (directory / filename,
                        *(directory / (filename + ext) for _, ext in _ENCODINGS))
            if p.is_file()]


def _engine_dir(variant: str, filename: str) -> Path:
    return _ENGINE_DIRS[variant] if filename in _VARIANT_FILES else _WEB_DIR


def _has_engine(variant: str) -> bool:
    return bool(_variants("bob.wasm", _ENGINE_DIRS[variant])
                and _variants("bob.js", _ENGINE_DIRS[variant]))


def _hash_paths(paths: list[Path]) -> str:
    key = tuple((str(p), p.stat().st_size, p.stat().st_mtime_ns) for p in paths)
    if key not in _tag_cache:
        h = hashlib.sha256()
        for p in paths:
            h.update(p.name.encode() + b"\0" + p.read_bytes())
        _tag_cache[key] = h.hexdigest()[:16]
    return _tag_cache[key]


def _engine_tag(variant: str) -> str:
    return _hash_paths([p for f in (*_VARIANT_FILES, *_SHARED_ENGINE_FILES)
                        for p in _variants(f, _engine_dir(variant, f))])


def _pack_tag() -> str:
    return _hash_paths([p for f in _PACK_FILES for p in _variants(f)])


def _wasm_size(variant: str) -> int:
    """Uncompressed size of the engine, for the progress bar.

    A gzip file ends with the original length (4 bytes, little endian).
    """
    for p in _variants("bob.wasm", _ENGINE_DIRS[variant]):
        if p.suffix == ".gz":
            return int.from_bytes(p.read_bytes()[-4:], "little")
    return 0


_CONFIG_RE = re.compile(r"(const GODOT_CONFIG = )(\{.*?\});")


def _versioned_page(html: str, variant: str = "2d") -> str:
    """Point the page at versioned, cacheable URLs and preload them.

    Godot loads ``<executable>.wasm``, its worklets and ``mainPack`` from
    its config and bob.js from a script tag; all are rewritten to
    ``v/<tag>/...``. ``fileSizes`` is keyed by those paths (it drives the
    progress bar). If the page looks different from what Godot 4.8
    writes, it is served unchanged: slower, but it still works.
    """
    m = _CONFIG_RE.search(html)
    if m is None or '<script src="bob.js"></script>' not in html:
        return html
    try:
        config = json.loads(m.group(2))
    except ValueError:
        return html
    engine = f"v/{_engine_tag(variant)}/bob"
    pack = f"v/{_pack_tag()}/bob.pck"
    sizes = config.get("fileSizes", {})
    config["executable"] = engine
    config["mainPack"] = pack
    config["fileSizes"] = {
        f"{engine}.wasm": _wasm_size(variant) or sizes.get("bob.wasm", 0),
        pack: sizes.get("bob.pck", 0),
    }
    html = html[:m.start(2)] + json.dumps(config, separators=(",", ":")) + html[m.end(2):]
    html = html.replace('<script src="bob.js"></script>',
                        f'<script src="{engine}.js"></script>', 1)
    # Start the two big downloads with the page instead of after bob.js
    # has loaded and run. as="fetch" + crossorigin matches Godot's own
    # fetch(), so the browser reuses the preloaded response.
    preload = (f'<link rel="preload" href="{engine}.wasm" as="fetch" crossorigin>'
               f'<link rel="preload" href="{pack}" as="fetch" crossorigin>'
               f'<link rel="preload" href="{engine}.js" as="script">')
    return html.replace("</head>", preload + "</head>", 1)


ADMIN_MARKER = '<meta name="bob-admin" content="1">'


@router.get("/bob", response_class=HTMLResponse)
async def bob_page(request: Request, engine: str = "2d"):
    """The Godot game, or the intro while no web export is present.

    ``?engine=3d`` runs the same game on the 3D engine (3D chapters); it
    quietly falls back to the 2D engine while no 3D build is present.
    """
    if not _GAME_HTML.is_file():
        return await bob_intro()
    variant = engine if engine in _ENGINE_DIRS and _has_engine(engine) else "2d"
    html = _versioned_page(_GAME_HTML.read_text(encoding="utf-8"), variant)
    # Godot's page loads bob.js, bob.wasm and bob.pck by relative URL.
    html = html.replace("<head>", f'<head>\n<base href="{_PLAY_BASE}">', 1)
    # The admin decision is made here, from the session cookie, never from
    # anything the page could set itself: the game only shows the admin-only
    # "Reset progress" when it finds this marker.
    if module_api is not None and await module_api.is_admin(request):
        html = html.replace("<head>", f'<head>\n{ADMIN_MARKER}', 1)
    return HTMLResponse(content=html, headers={"Cache-Control": "no-cache", "Vary": "Cookie"})


@router.get("/bob/intro", response_class=HTMLResponse)
async def bob_intro():
    """The original JS intro: position and velocity in 1D."""
    html = (_TEMPLATES_DIR / "bob.html").read_text(encoding="utf-8")
    return HTMLResponse(content=html.replace("{{VERSION}}", _version()))


def _serve_play(filename: str, request: Request, cache_control: str,
                variant: str = "2d") -> Response:
    if "/" in filename or "\\" in filename or filename.startswith("."):
        raise HTTPException(status_code=404)
    media_type = _PLAY_MIME.get(Path(filename).suffix.lower())
    if media_type is None:
        raise HTTPException(status_code=404)
    root = _engine_dir(variant, filename).resolve()
    variants = [p.resolve() for p in _variants(filename, root)]
    if not variants or any(root not in p.parents for p in variants):
        raise HTTPException(status_code=404)

    accepted = {e.split(";")[0].strip().lower()
                for e in request.headers.get("accept-encoding", "").split(",")}
    path, encoding = None, None
    for enc, ext in _ENCODINGS:
        candidate = root / (filename + ext)
        if enc in accepted and candidate in variants:
            path, encoding = candidate, enc
            break
    if path is None:
        plain = root / filename
        path = plain if plain in variants else None

    headers = {"Cache-Control": cache_control, "Vary": "Accept-Encoding"}
    if path is None:
        # Only compressed copies and a client that takes none of them:
        # unpack the gzip one (every export writes it).
        gz = root / (filename + ".gz")
        if gz not in variants:
            raise HTTPException(status_code=404)
        return Response(content=gzip.decompress(gz.read_bytes()),
                        media_type=media_type, headers=headers)

    if filename in _PACK_FILES:
        tag = _pack_tag()
    elif filename in _VARIANT_FILES or filename in _SHARED_ENGINE_FILES:
        tag = _engine_tag(variant)
    else:
        tag = f"{path.stat().st_size:x}-{path.stat().st_mtime_ns:x}"
    etag = f'"{tag}-{encoding or "identity"}"'
    headers["ETag"] = etag
    if request.headers.get("if-none-match") == etag:
        return Response(status_code=304, headers=headers)
    if encoding:
        headers["Content-Encoding"] = encoding
    return FileResponse(path, media_type=media_type, headers=headers)


@router.get("/bob/play/{filename}")
async def bob_play_asset(filename: str, request: Request):
    """Serve the Godot web export at a stable URL.

    Revalidated with a content ETag on every load. The game page itself
    uses the versioned route below; this one stays for old pages and
    direct links (always the 2D engine). bob.wasm is stored only as .br
    and .gz and sent with the matching Content-Encoding (every browser
    that runs WebAssembly takes both), so the Pi ships a fraction of the
    raw engine.
    """
    return _serve_play(filename, request, "no-cache")


@router.get("/bob/play/v/{tag}/{filename}")
async def bob_play_versioned(tag: str, filename: str, request: Request):
    """Serve an export file under its content tag, cacheable for a year.

    The tag says which engine the file belongs to. A tag that is not
    current (a page loaded just before a deploy) still gets the current
    2D file, only without the long cache lifetime.
    """
    variant = next((v for v in _ENGINE_DIRS if _has_engine(v)
                    and tag == _engine_tag(v)), "2d")
    if filename in _PACK_FILES:
        immutable = tag == _pack_tag()
    elif filename in _VARIANT_FILES or filename in _SHARED_ENGINE_FILES:
        immutable = tag == _engine_tag(variant)
    else:
        immutable = False
    return _serve_play(filename, request,
                       _IMMUTABLE if immutable else "no-cache", variant)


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
                  _WEB_DIR / "bob.wasm.br",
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
