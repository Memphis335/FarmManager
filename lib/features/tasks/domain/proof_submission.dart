import '../../../core/domain/domain_enums.dart';

/// Checks that a completion captured every proof type the task requires.
abstract final class ProofSubmission {
  static List<ProofType> missing({
    required List<ProofType> required,
    required bool hasPhoto,
    required bool hasSignature,
    required bool hasGps,
  }) {
    final missing = <ProofType>[];
    for (final type in required) {
      final present = switch (type) {
        ProofType.photo => hasPhoto,
        ProofType.signature => hasSignature,
        ProofType.gps => hasGps,
      };
      if (!present && !missing.contains(type)) {
        missing.add(type);
      }
    }
    return missing;
  }

  /// Null when the submission may be queued.
  static String? validationMessage({
    required List<ProofType> required,
    required bool hasPhoto,
    required bool hasSignature,
    required bool hasGps,
  }) {
    final gaps = missing(
      required: required,
      hasPhoto: hasPhoto,
      hasSignature: hasSignature,
      hasGps: hasGps,
    );
    if (gaps.isEmpty) return null;
    if (gaps.length == 1) {
      return switch (gaps.single) {
        ProofType.photo => 'Add a photo before submitting.',
        ProofType.signature => 'Add your signature before submitting.',
        ProofType.gps => 'Capture your location before submitting.',
      };
    }
    final labels = gaps.map(_label).toList();
    return 'Add the required proof before submitting: ${_join(labels)}.';
  }

  static String _label(ProofType type) {
    return switch (type) {
      ProofType.photo => 'a photo',
      ProofType.signature => 'a signature',
      ProofType.gps => 'a GPS location',
    };
  }

  static String _join(List<String> labels) {
    if (labels.length == 2) {
      return '${labels[0]} and ${labels[1]}';
    }
    final head = labels.sublist(0, labels.length - 1).join(', ');
    return '$head, and ${labels.last}';
  }
}
