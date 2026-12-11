import fs from 'node:fs';
for(const f of ['Onest-Variable.ttf','OFL-Onest.txt'])fs.copyFileSync(new URL('../../assets/fonts/'+f,import.meta.url),new URL('./'+f,import.meta.url));
