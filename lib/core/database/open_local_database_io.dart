import 'isar_local_database_store.dart';
import 'local_database_store.dart';

Future<LocalDatabaseStore> openLocalDatabase() {
  return IsarLocalDatabaseStore.open();
}
