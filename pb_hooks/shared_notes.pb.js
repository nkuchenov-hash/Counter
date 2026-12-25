/// <reference path="../pb_data/types.d.ts" />
routerAdd("POST", "/api/lifeos/notes/share/{id}", e =>
    require(__hooks + "/shared_notes_helpers.js").manage(e), $apis.requireAuth("profiles"));
routerAdd("GET", "/api/lifeos/notes/share/{id}", e =>
    require(__hooks + "/shared_notes_helpers.js").status(e), $apis.requireAuth("profiles"));
// Public, synthetic same-origin crawler control. Contains no note, capability,
// database access, user input, tracking script, or redirect.
routerAdd("GET", "/api/lifeos/share-preview-check-20261225", e =>
    require(__hooks + "/shared_notes_page.js").previewControl(e));
routerAdd("GET", "/api/lifeos/shared-note/{key}", e =>
    require(__hooks + "/shared_notes_helpers.js").page(e));
routerAdd("GET", "/api/lifeos/shared-note/{key}/data", e =>
    require(__hooks + "/shared_notes_helpers.js").read(e));
routerAdd("POST", "/api/lifeos/shared-note/{key}/data", e =>
    require(__hooks + "/shared_notes_helpers.js").write(e));
routerAdd("GET", "/api/lifeos/shared-note/{key}/document", e =>
    require(__hooks + "/shared_notes_helpers.js").readDocument(e));
routerAdd("POST", "/api/lifeos/shared-note/{key}/document", e =>
    require(__hooks + "/shared_notes_helpers.js").writeDocument(e));
onRecordUpdateExecute(e =>
    require(__hooks + "/shared_notes_helpers.js").ownerUpdate(e), "plans");
