import {defineConfig} from 'vite';
import {resolve} from 'node:path';
export default defineConfig({base:'./',build:{rollupOptions:{input:Object.fromEntries(['index','vanilla','react','vue'].map(n=>[n,resolve(import.meta.dirname,n+'.html')]))}}});
