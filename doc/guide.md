## Getting started

Suppose a reader needs to remember its last open chapter. The browser can use local storage and a phone can use preferences. Both hosts can accept the same request from the reader through `PlatformServices`.

If your shared app already imports `package:arcane_ui/arcane_ui.dart`, it has access to the platform API. For a standalone Dart package that only needs the service contracts, add the platform package directly.

```sh
dart pub add arcane_ui_platform:0.1.0-beta.1
```

Save this example as `bin/chapter.dart` and run `dart run bin/chapter.dart`. It prints `Maps`. The map lasts for the lifetime of this process.

```dart
import 'package:arcane_ui_platform/arcane_ui_platform.dart';

Future<void> main() async {
  final preferences = <String, String>{};
  final services = PlatformServices()
    ..register(Operation.write, (entry) {
      preferences[entry.key] = entry.value;
      return const Result<void>.success(null);
    })
    ..register(Operation.read, (key) {
      return Result.success(preferences[key]);
    });

  final saved = await services.call(
    Operation.write,
    (key: 'chapter', value: 'Maps'),
  );
  if (!saved.ok) throw StateError('Write failed');
  final chapter = await services.call(Operation.read, 'chapter');
  if (!chapter.ok) throw StateError('Read failed');
  print(chapter.value ?? 'Introduction');
}
```

Keep the same registry when changing screens. Creating a new map at every build would lose the selected chapter. In a real app, let the host construct the registry and pass it to the shared application.

## Choose a host

Use `nativeServices()` from the Flutter adapter or `webServices()` from the Jaspr adapter. A plain `PlatformServices()` starts with no handlers, which is useful in tests and server-side rendering.

| Task | Operations | Host behavior |
| --- | --- | --- |
| Remember a preference | `read`, `write` | Browser local storage or native shared preferences |
| Protect an entry | `secureRead`, `secureWrite`, `secureDelete` | Requires protected storage on the host |
| Import a file | `pick`, `photo`, `camera` | Availability depends on the host and device |
| Keep a file for later | `store`, `load` | The web adapter requires a secure context with Cache Storage |
| Export a file | `save` | Starts a browser download or saves a native attachment |
| Send text | `copy`, `paste`, `share` | Browser permission and user interaction rules apply |

Call `services.supports(Operation.camera)` before showing a camera action. This checks whether a handler exists. The user can still decline access, and the device can still lack a working camera. Offer a photo picker when it is available.

## Handle each outcome

Every call returns a `Future<Result<O>>`. The status determines how to interpret the value. A successful preference read can return null when the key is missing. A successful write returns no data.

| Status | Suggested response |
| --- | --- |
| `success` | Apply the change or interpret an optional result |
| `cancelled` | Keep the existing selection and close the picker |
| `permissionDenied` | Explain which permission the action needs |
| `unavailable` | Offer another supported action |
| `failure` | Preserve the previous state and offer a retry |

Use `null` as the input to an operation whose input type is `void`. This helper can run on any host. Keep the import from the first example for the remaining snippets.

```dart
Future<String> pasteChapter(PlatformServices services) async {
  final result = await services.call(Operation.paste, null);
  return switch (result.status) {
    ServiceStatus.success => result.value ?? '',
    ServiceStatus.cancelled => 'Paste cancelled',
    ServiceStatus.permissionDenied => 'Allow clipboard access',
    ServiceStatus.unavailable => 'Type the chapter name',
    ServiceStatus.failure => 'Try pasting again',
  };
}
```

A missing handler produces `unavailable`. If a handler throws, the registry returns `failure` and records the exception in `error`. Use that field for diagnostics after removing sensitive values.

## Add a typed operation

Define one constant in shared code and use it for both registration and calls. The first type parameter describes the request and the second describes the successful response. The registry looks up the operation object, so recreating a nonconstant operation with the same name can lead to an unavailable result.

```dart
const chapterCount = Operation<String, int>('reader.chapterCount');

void registerLibrary(PlatformServices services, Map<String, int> books) {
  services.register(chapterCount, (title) {
    final count = books[title];
    if (count == null) {
      return Result<int>.problem(
        ServiceStatus.failure,
        StateError('Unknown book'),
      );
    }
    return Result.success(count);
  });
}
```

Call `registerLibrary(services, {'Atlas': 12})` once during setup. Then `await services.call(chapterCount, 'Atlas')` returns a successful result containing 12. A handler can also return a future if the lookup needs a database.

## Isolate a window

A window displaying a sample book might need a different chapter count. Create a scope and register an override there.

```dart
Future<void> previewBook(PlatformServices app) async {
  registerLibrary(app, {'Atlas': 12});
  final preview = app.scoped();
  registerLibrary(preview, {'Atlas': 2});

  final sample = await preview.call(chapterCount, 'Atlas');
  final full = await app.call(chapterCount, 'Atlas');
  print([sample.value, full.value]); // [2, 12]
}
```

The child copies the current handler table. Later registrations in the parent do not propagate to existing children. Copied handlers still close over the same objects. If a preview needs isolated preferences, replace both its read and write handlers with handlers backed by a separate map.

## Read files within a limit

A `SharedFile` provides a name, byte length and stream factory. Keep host paths and opaque handles inside the adapter. Before replacing a cover image, read it with a size limit and ask the host to decode it.

```dart
Future<Result<SharedFile>> chooseCover(PlatformServices services) async {
  final picked = await services.call(Operation.photo, null);
  final file = picked.value;
  if (!picked.ok || file == null) return picked;
  try {
    final bytes = await file.bytes(limit: 4 * 1024 * 1024);
    final check = await services.call(Operation.validateImage, bytes);
    if (!check.ok) {
      return Result<SharedFile>.problem(check.status, check.error);
    }
    return Result.success(SharedFile.memory(
      safeName(file.name),
      bytes,
      mimeType: file.mimeType,
    ));
  } catch (error) {
    return Result<SharedFile>.problem(ServiceStatus.failure, error);
  }
}
```

This keeps the validated bytes available for preview and saving. Replace the current cover only after success. On Android, check `recoverImage` after activity recreation and apply the same validation to any recovered file.

The default limit for `bytes()` is 16 MiB. For larger transfers, consume `checkedRead()` incrementally. It rejects a negative length, extra bytes and incomplete transfers. Write to a temporary destination and commit only after the stream ends successfully. The lower-level `openRead()` exposes the original stream without these checks.

## Protect stored values

Use `secureWrite` with a `(key: ..., value: ...)` record, `secureRead` with a key and `secureDelete` to remove one entry. When secure storage is unavailable, keep the user signed out or offer a session without persistence. Never silently move secrets into ordinary preferences. The browser adapter does not register secure storage handlers.

## Respond to lifecycle changes

Subscribe to `services.lifecycle` when a view starts and cancel the subscription when it closes. A scoped registry shares its parent's stream. The browser reports `hidden` and `active` on visibility changes. Flutter also reports `inactive`, `paused` and `detached`. Save important edits when they happen, since a process can exit before a final lifecycle event arrives.

To test a flow, inject a fresh registry. First leave the operation unregistered and verify the fallback. Then register a handler returning `Result.problem(ServiceStatus.cancelled)` and verify that the old selection survives. Finally return a successful value and check that the view updates once.
