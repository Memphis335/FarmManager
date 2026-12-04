/// Private `task-proofs` keys.
///
/// `{businessId}/{taskId}/{employeeId}/{photo|signature}/{file}`
abstract final class ProofObjectPath {
  static const photoKind = 'photo';
  static const signatureKind = 'signature';
  static const bucketMarker = '/task-proofs/';

  static String build({
    required String businessId,
    required String taskId,
    required String employeeId,
    required String kind,
    required String fileName,
  }) {
    _segment(businessId, 'businessId');
    _segment(taskId, 'taskId');
    _segment(employeeId, 'employeeId');
    _segment(kind, 'kind');
    _segment(fileName, 'fileName');
    if (kind != photoKind && kind != signatureKind) {
      throw ArgumentError.value(kind, 'kind', 'must be photo or signature');
    }
    return '$businessId/$taskId/$employeeId/$kind/$fileName';
  }

  /// [stored] is either an object key or a legacy public/signed URL.
  static String? keyFromStored(String? stored) {
    if (stored == null) return null;
    final trimmed = stored.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('task-proofs/')) {
      return _stripQuery(trimmed.substring('task-proofs/'.length));
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      return _stripQuery(trimmed);
    }
    final index = trimmed.indexOf(bucketMarker);
    if (index == -1) return null;
    final key = trimmed.substring(index + bucketMarker.length);
    if (key.isEmpty) return null;
    return Uri.decodeComponent(_stripQuery(key));
  }

  static String proofFileName({
    required String id,
    required String kind,
    String? hint,
  }) {
    _segment(id, 'id');
    return '$id${proofExtension(hint: hint, kind: kind)}';
  }

  static String proofExtension({String? hint, required String kind}) {
    final leaf = hint == null ? '' : hint.split(RegExp(r'[\\/]')).last;
    final match = RegExp(
      r'\.(png|jpe?g|webp)$',
      caseSensitive: false,
    ).firstMatch(leaf);
    if (match == null) {
      return kind == signatureKind ? '.png' : '.jpg';
    }
    return switch (match.group(1)!.toLowerCase()) {
      'png' => '.png',
      'webp' => '.webp',
      _ => '.jpg',
    };
  }

  static String contentTypeFor(String fileName) {
    if (fileName.endsWith('.png')) return 'image/png';
    if (fileName.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static String _stripQuery(String value) {
    final query = value.indexOf('?');
    if (query == -1) return value;
    return value.substring(0, query);
  }

  static void _segment(String value, String name) {
    if (value.isEmpty || value.contains('/') || value.contains('\\')) {
      throw ArgumentError.value(value, name, 'must be a single path segment');
    }
  }
}
