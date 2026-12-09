from pathlib import Path
import re
sdk=Path('/tmp/iw17/extension')
dest=Path('/tmp/iw17-site/Lab')
# Use the shipped host template rather than a legacy documentation example.
html=(sdk/'Index.html').read_text(encoding='utf-8-sig')
html=html.replace('/IW17/IntraWeb/','../IntraWeb/').replace('/IW17/Index.css','../IntraWeb-host.css')
(dest.parent/'IntraWeb-host.css').write_bytes((sdk/'Index.css').read_bytes())
# The SDK host template may refer to extension-only diagnostic assets.
# Keep the real host structure and initialization intact.
html=html.replace('</head>','<link rel="stylesheet" href="./reference.css"><link rel="stylesheet" href="./lab.css"></head>')
(dest/'index.html').write_text(html,encoding='utf-8')
# Report the actual generation convention without copying vendor sample sources into git.
for f in sdk.glob('Source/JavaScript/Demos/Guess*/**/*.gen.js'):
    print('GEN',f.relative_to(sdk),f.read_text(encoding='utf-8-sig')[:2500])
