/// No-op on non-web. On web, usePathUrlStrategy() is used from flutter_web_plugins so OAuth redirect to /?code=... is served correctly (avoids 404).
void usePathUrlStrategy() {}

/// Guest capability routes do not update browser history on native builds.
void setUrlStrategy(Object? strategy) {}
