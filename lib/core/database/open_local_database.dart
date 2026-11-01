import 'local_database_store.dart';

import 'open_local_database_stub.dart'
    if (dart.library.io) 'open_local_database_io.dart'
    if (dart.library.html) 'open_local_database_web.dart' as platform;

Future<LocalDatabaseStore> openLocalDatabase() => platform.openLocalDatabase();
