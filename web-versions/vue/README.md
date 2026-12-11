# LIFE OS Vue client

Independent implementation: Vue components, own domain model, storage, CSS, tests, and build. Never import code from IntraWeb or Flutter. Existing backend/API and approved design are external compatibility requirements, not shared client modules.

From this directory:
```
node prepare.mjs
node --test src/domain/notes.test.mjs
npm install
npm run build
npm run dev
```

The current screen is a plain-text Notes prototype with local demo data, not full B1 parity. See screen-registry.json. Production auth, offline durability and sync are not connected.
