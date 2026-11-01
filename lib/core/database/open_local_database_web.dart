import 'local_database_store.dart';
import 'memory_local_database_store.dart';

Future<LocalDatabaseStore> openLocalDatabase() async {
  return MemoryLocalDatabaseStore();
}
