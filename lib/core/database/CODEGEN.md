# Code generation strategy

## Conflict: `isar_generator` vs `json_serializable`

Both generators depend on incompatible `source_gen` major versions (`isar_generator` 3.x → `source_gen` ^1.x; current `json_serializable` 6.x → `source_gen` ^4.x). They cannot coexist in one `pubspec.yaml` without broken resolution.

**Choice for Farm Manager:**

| Layer | Serialization |
|--------|----------------|
| Supabase API models (`lib/features/**/data/models/`) | **Hand-written** `fromJson` / `toJson` / `copyWith` + `equatable` |
| Isar local entities (`lib/core/database/local_task.dart`) | **`isar_generator`** via `build_runner` 2.4.x |

We removed `json_serializable` from dev dependencies and pinned `build_runner: ^2.4.13` alongside `isar_generator: ^3.1.0+1`.

## Regenerate Isar schemas

```bash
dart run build_runner build --delete-conflicting-outputs
```

Commit generated `*.g.dart` files so CI and contributors without running codegen still analyze cleanly.

If you later need JSON codegen, prefer a **separate Dart package** (e.g. `farm_manager_api_models/`) with its own dev_dependencies, or migrate to a single generator stack when Isar supports newer `source_gen`.
