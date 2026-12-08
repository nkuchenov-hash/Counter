/// <reference path="../pb_data/types.d.ts" />
// New explicit-time commitments retain their priority across clients.
// Legacy rows are unchanged; their existing fixed-tag policies still apply.
migrate(function(app) {
  const plans = app.findCollectionByNameOrId("plans");
  if (!plans.fields.getByName("is_time_fixed")) {
    plans.fields.add(new BoolField({name: "is_time_fixed"}));
    app.save(plans);
  }
}, function(app) {
  // Retain user-selected commitments on rollback; old clients ignore the field.
});
