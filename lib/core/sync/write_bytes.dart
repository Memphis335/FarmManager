import 'write_bytes_stub.dart'
    if (dart.library.io) 'write_bytes_io.dart' as platform;

Future<void> writeBytesToPath(String path, List<int> bytes) =>
    platform.writeBytesToPath(path, bytes);
