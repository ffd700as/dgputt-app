# Keep default Wear/Compose behavior. Minification is disabled for now; when
# enabled for release, the Java-serialized Data Layer payloads only use core JDK
# collection types (HashMap/ArrayList) which R8 never renames, so no extra rules
# are required for interop with the phone-side watch_connectivity plugin.
