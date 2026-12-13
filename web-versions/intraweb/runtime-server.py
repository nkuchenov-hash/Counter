"""Local CI only: support official SDK's Windows-style case-insensitive paths.
Never expose files outside the IntraWeb test directory.
"""
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from urllib.parse import urlsplit, unquote

ROOT = Path(__file__).resolve().parent

class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def translate_path(self, path):
        parts = unquote(urlsplit(path).path).split('/')
        current = ROOT
        for part in parts:
            if not part or part == '.':
                continue
            if part == '..' or '\\' in part:
                return str(ROOT / '__invalid_path__')
            direct = current / part
            if not direct.exists() and current.is_dir():
                matches = [p for p in current.iterdir() if p.name.casefold() == part.casefold()]
                if len(matches) == 1:
                    direct = matches[0]
            current = direct
        if not current.resolve().is_relative_to(ROOT):
            return str(ROOT / '__invalid_path__')
        return str(current)

ThreadingHTTPServer(('127.0.0.1', 8796), Handler).serve_forever()
