# arcane_ui_platform

Typed service requests, capability discovery, file streams and lifecycle events for shared Arcane UI applications.

[Guide](https://timezone-llc.github.io/arcane_ui_platform/) · [API reference](https://pub.dev/documentation/arcane_ui_platform/latest/) · [pub.dev](https://pub.dev/packages/arcane_ui_platform)

Create a constant `Operation<I, O>` in shared code and register it on a `PlatformServices` instance in each supporting host. Check `supports` before calling and handle cancellation separately from failure. Read large files with `SharedFile.openRead()`.

Use `Operation.secureWrite` for a protected key and value, `Operation.secureRead` to retrieve it and `Operation.secureDelete` to remove just that entry. Check the result status before interpreting a null value. Hosts without protected storage return `ServiceStatus.unavailable`. Avoid falling back to ordinary preferences for private data.

Version 0.6.1 targets Dart 3.13. Use the same version of every Arcane UI package across the shared app and hosts. The 0.1.0 preview ran under Wine as a cross-compiled Windows x64 build. Version 0.6.1 has not been tested on Windows or on a physical phone.

## Development

Run the package checks from this directory.

```sh
dart pub get
dart analyze
dart test
```

[Arcane UI repositories](https://github.com/TimeZone-LLC/arcane_ui#development)
