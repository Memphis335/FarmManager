import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'local_task.dart';

Future<Isar> openIsarDatabase() async {
  final dir = await getApplicationDocumentsDirectory();
  return Isar.open(
    [LocalTaskSchema, LocalTaskCompletionSchema],
    directory: dir.path,
    name: 'farm_manager',
  );
}
