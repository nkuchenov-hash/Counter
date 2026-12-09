from pathlib import Path
import shutil
sdk=Path('/tmp/iw-mega/extension')
base=Path('experiments/technology-lab/web/dist')
dst=base/'intraweb-mega'
shutil.copytree(base/'intraweb',dst,dirs_exist_ok=True)
shutil.copytree(sdk/'IntraWeb',dst/'IntraWeb',dirs_exist_ok=True)
html=(sdk/'IndexMax.html').read_text(encoding='utf-8-sig')
html=html.replace('/IW17/IntraWeb/','../IntraWeb/').replace('/IW17/Index.css','../IntraWeb-host.css')
html=html.replace('</head>','<link rel="stylesheet" href="./reference.css"><link rel="stylesheet" href="./lab.css"></head>')
# Official IndexMax first attempts project-local Mega; stage the exact vendor file there.
shutil.copyfile(sdk/'IntraWeb/IntraWebMega.js',dst/'Lab/IntraWebMega.js')
shutil.copyfile(sdk/'Index.css',dst/'Lab/Index.css')
(dst/'Lab/index.html').write_text(html,encoding='utf-8')
# Match case-insensitive Windows package paths on a static Linux host without editing SDK.
for f in list((dst/'IntraWeb').rglob('Checkbox.js')):
    alias=f.with_name('CheckBox.js')
    if not alias.exists(): shutil.copyfile(f,alias)
assert (dst/'IntraWeb/IntraWebMega.js').is_file()
print('Official IndexMax template enabled; SDK 17.0.52')
