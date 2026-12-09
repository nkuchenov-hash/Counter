import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
const source='cfdd8e3a2ccd469cd82c236e497460ccbd30670d';
const html=execFileSync('git',['show',source+':design-ideas/notes-editors.html'],{encoding:'utf8',maxBuffer:10*1024*1024});
function change(text,from,to){if(!text.includes(from))throw Error('Missing reference anchor: '+from.slice(0,100));return text.replace(from,to);}
if(!html.trimEnd().endsWith('</script></body></html>'))throw Error('Unexpected reference markup');
fs.mkdirSync('html-first-dist/reference',{recursive:true});
fs.mkdirSync('html-first-dist/assets/assets/fonts',{recursive:true});
fs.copyFileSync('assets/fonts/Onest-Variable.ttf','html-first-dist/assets/assets/fonts/Onest-Variable.ttf');
fs.copyFileSync('assets/fonts/OFL-Onest.txt','html-first-dist/assets/assets/fonts/OFL-Onest.txt');
fs.writeFileSync('html-first-dist/reference/notes-editors.html',html);
let app=change(html,"url('../assets/assets/fonts/Onest-Variable.ttf')","url('./assets/assets/fonts/Onest-Variable.ttf')");
app=change(app,'</style></head>','</style><link rel="stylesheet" href="editor-refinements.css"></head>');
app=change(app,'class="build-id">v45','class="build-id">HTML 2');
app=change(app,'Дизайн-макет B1 · 27.11.2026 · просмотр и набор заметки','B1 · HTML-first · уточнённая геометрия');
app=change(app,'Демонстрационный HTML, не приложение LIFE OS. Содержимое можно редактировать; изменения не сохраняются после перезагрузки.','HTML-first · локальные черновики сохраняются в браузере. Сервер LIFE OS пока не подключён.');
// v3.20 category sheet: one root add action, one row-level child add;
// retain named creation in an empty filtered list.
app=change(app,'<button class="cat-tree-root-add cat-tree-top" data-cat-create="">\x27+catSvg(\x27plus\x27)+\x27Добавить категорию</button>','');
app=change(app,"+'<button class=\"cat-tree-root-add cat-tree-inside\" data-cat-create=\"'+esc(path)+'\">'+catSvg('plus')+'Добавить в «'+esc(n.name)+'»</button>'","");
app=change(app,'</script></body></html>','</script><script src="local-drafts.js"></script></body></html>');
fs.writeFileSync('html-first-dist/index.html',app);
for(const name of ['local-drafts.js','editor-refinements.css'])fs.copyFileSync('web-first/editor/'+name,'html-first-dist/'+name);
fs.writeFileSync('html-first-dist/build.txt',process.env.GITHUB_SHA??'local');
