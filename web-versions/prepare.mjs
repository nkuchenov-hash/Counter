import fs from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
const root=path.dirname(fileURLToPath(import.meta.url));
fs.copyFileSync(path.join(root,'../assets/fonts/Onest-Variable.ttf'),path.join(root,'shared/Onest-Variable.ttf'));
fs.copyFileSync(path.join(root,'../assets/fonts/OFL-Onest.txt'),path.join(root,'shared/OFL-Onest.txt'));
fs.mkdirSync(path.join(root,'intraweb/shared'),{recursive:true});
for(const f of ['notes.mjs','theme.css','Onest-Variable.ttf','OFL-Onest.txt'])fs.copyFileSync(path.join(root,'shared',f),path.join(root,'intraweb/shared',f));
