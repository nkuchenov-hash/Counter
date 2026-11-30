/// <reference path="../pb_data/types.d.ts" />
// Data-only compatibility migration for the former name-based runtime rule.
// Existing explicit zones (including profile overrides), plans, records,
// ownership and relations are never changed. No runtime name matching remains.
migrate((app) => {
  const names = ["price reporter", "price reporter inc.", "price reporter inc"];
  let offset = 0;
  let changed = 0;
  const pageSize = 200;
  while (true) {
    const rows = app.findRecordsByFilter("categories", 'id != ""', "id", pageSize, offset);
    for (const row of rows) {
      const name = String(row.getString("name") || "").trim().toLowerCase();
      if (!names.includes(name) || !row.getString("user_id") ||
          row.getBool("is_archived") ||
          String(row.getString("default_plan_timezone") || "").trim()) continue;
      row.set("default_plan_timezone", "America/New_York");
      app.save(row);
      changed++;
    }
    if (rows.length < pageSize) break;
    offset += rows.length;
  }
  console.log("category_planning_clock_backfill: updated=" + changed);
}, (app) => {
  // No destructive rollback: explicit user choices made later must survive.
});
