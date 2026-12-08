from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from urllib.parse import unquote, urlsplit
ROOT=Path('/tmp/iw17-site').resolve()
class Handler(SimpleHTTPRequestHandler):
    def __init__(self,*args,**kwargs): super().__init__(*args,directory=str(ROOT),**kwargs)
    def translate_path(self,path):
        p=ROOT
        for part in unquote(urlsplit(path).path).split('/'):
            if not part or part=='.': continue
            if part=='..': return str(ROOT/'__blocked__')
            exact=p/part
            if not exact.exists() and p.is_dir():
                matches=[x for x in p.iterdir() if x.name.casefold()==part.casefold()]
                if len(matches)==1:
                    print('Case-insensitive request:',part,'->',matches[0].name,flush=True)
                    exact=matches[0]
            p=exact
        resolved=p.resolve()
        return str(resolved if resolved.is_relative_to(ROOT) else ROOT/'__blocked__')
ThreadingHTTPServer(('127.0.0.1',4180),Handler).serve_forever()
