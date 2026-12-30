/// <reference path="../pb_data/types.d.ts" />
// Additive only. Existing Material icon_code_point, owner, names and relations
// remain unchanged. Empty semantic key/revision zero means not yet migrated.
migrate(app => {
    const categories = app.findCollectionByNameOrId("categories");
    if (!categories.fields.getByName("icon_key"))
        categories.fields.add(new TextField({name: "icon_key", max: 160}));
    if (!categories.fields.getByName("icon_filled"))
        categories.fields.add(new BoolField({name: "icon_filled"}));
    if (!categories.fields.getByName("icon_revision"))
        categories.fields.add(new NumberField({name: "icon_revision", min: 0, onlyInt: true}));
    if (!categories.fields.getByName("icon_operation_id"))
        categories.fields.add(new TextField({name: "icon_operation_id", max: 80}));
    app.save(categories);
}, app => {
    // Deliberately retain additive columns if an older app is restored:
    // rolling back code must never erase already-synchronized icon choices.
});
