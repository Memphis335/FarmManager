import 'read_file_bytes_stub.dart'
    if (dart.library.io) 'read_file_bytes_io.dart' as platform;

Future<List<int>> readFileBytes(String path) => platform.readFileBytes(path);
