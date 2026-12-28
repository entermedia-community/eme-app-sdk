---
name: eme-app-data-screens
description: Use after an EME app is scaffolded, when planning or building what it does — which mediadb tables it needs, its dashboard or backend, and its lists, forms and input screens. Covers reusing existing catalog tables, the approval the user gives before each part, and how to read and write rows from Flutter through the app's Repository.
---

# Tables, dashboard and screens of an EME app

Three parts, in this order. **Show each plan to the user and wait for approval before building it.**

Skills named below without a path are in the server's `.agents/skills/`.

## 1. Tables

**All app data lives in mediadb**, the server's own database, reached over `/site/mediadb/services`. No SQLite,
no Firebase or other database, no local file as the source of truth.

1. List what the app has to store.
2. Look for tables that already exist: `plugins/catalog/html/data/fields/` has media assets, entities, users,
   comments, notifications and many more. Prefer reusing them.
3. Show the user the tables with their fields and types, and say which exist and which are new.
4. After approval, create them with `plugins/catalog/.agents/skills/catalog-table-creator/SKILL.md`. Check
   the field XML with the field definitions skill (`field-definitions-maintenance`, on some servers
   `mediadb-field-definitions`), then load the lists with `reload-list-data`.

Tables for one client belong in that client's own plugin or catalog fork, not in the shared catalog plugin. See
`add-server-plugin`, and ask when unsure.

## 2. Dashboard and backend

Ask what it should show, where the data comes from and who may see it. Many apps need no server code, because
the REST services cover reading, searching and saving.

When they do: Java beans in a plugin, no Groovy, `bin/restart.sh` after changes. Follow the server's `AGENTS.md`,
and `plugins/mediadb/.agents/skills/add-rest-service-endpoint/SKILL.md` for a new endpoint.

Permissions are enforced on the server. Hiding a button in the app is not protection.

## 3. Screens

Agree on the screens and the fields of each. For every feature:

1. Create `lib/features/<feature>/` with its pages and its state.
2. Add the route inside the `ShellRoute` in `lib/router.dart`.
3. If it is a main section, add it to `_sections` in `lib/features/shell/app_shell.dart`.
4. Replace the placeholder `HomePage` with the app's real first screen.

Read and write through `Repository` (`lib/data/repository.dart`):

```dart
final suppliersProvider = FutureProvider<RecordPage>(
  (ref) => ref.watch(repositoryProvider).search('supplier'),
);

final id = await ref.read(repositoryProvider).save('supplier', supplier.id, {'name': name});
ref.invalidate(suppliersProvider);
```

- `search` takes mediadb terms, described in `mediadb-api`:
  `[{'field': 'name', 'operation': 'contains', 'value': text}]`. It returns one page; load more while `hasMore`.
- `save` with an unknown id creates a row with a **different** id. Use the id it returns.
- Endpoints beyond tables: call `ApiClient` from a method in `Repository`, not from a widget.
- The table field named `description` is search text, not a description. Show `longdescription`.
- Give each table a small class with typed getters in `lib/data/models.dart`.

Every screen that loads data needs its loading, empty and error states. Show the error and a way to retry. Never
replace a failure with sample data or an empty list.

## Check before showing it

```bash
flutter analyze && flutter test
```

Add widget tests for the main flows, with `repositoryProvider` overridden by a fake that lives in `test/`. Set a phone
size in each test as `pumpApp` in `test/app_test.dart` does; the default 800x600 hides overflow. Then try it
against the real server with `./dev.sh`, and go on to `publish-eme-app` once the user is happy.
