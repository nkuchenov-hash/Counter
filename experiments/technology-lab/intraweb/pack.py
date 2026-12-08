from pathlib import Path
import json,shutil
src=Path('/tmp/iw17-site')
dst=Path('/tmp/iw17-public')
paths=json.loads(Path('/tmp/iw17-loaded-paths.json').read_text())
for path in paths:
    if path=='/' or path.endswith('/'): continue
    parts=Path(path.lstrip('/')).parts
    if not parts or '..' in parts: raise ValueError(path)
    p=src
    for part in parts:
        q=p/part
        if not q.exists():
            matches=[x for x in p.iterdir() if x.name.casefold()==part.casefold()]
            if len(matches)!=1: raise FileNotFoundError(path)
            q=matches[0]
        p=q
    if not p.is_file(): continue
    target=dst.joinpath(*parts)
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(p,target)
# Include the authored application, not the SDK developer extension.
for p in (src/'Lab').iterdir():
    if p.is_file():
        (dst/'Lab').mkdir(parents=True,exist_ok=True)
        shutil.copyfile(p,dst/'Lab'/p.name)
(dst/'index.html').write_text('<!doctype html><meta charset="utf-8"><meta http-equiv="refresh" content="0;url=Lab/index.html"><a href="Lab/index.html">IntraWeb LIFE OS</a>')
print('Public deployment files:',sum(p.is_file() for p in dst.rglob('*')))
