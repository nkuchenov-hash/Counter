// Transport-only: persist the app's two explicit record writes atomically.
// Never read/change record rows and retain existing batch limits if enabled.
migrate((app) => {
    const settings = app.settings();
    if (settings.batch.enabled && settings.batch.maxRequests >= 2) return;
    if (!settings.batch.enabled) settings.batch.maxRequests = 2;
    else settings.batch.maxRequests = Math.max(2, settings.batch.maxRequests);
    settings.batch.enabled = true;
    app.save(settings);
}, () => {
    // Don't disable a shared transport on rollback; prior app clients don't
    // use it. This migration alone is not a timeline schema/data change.
});
