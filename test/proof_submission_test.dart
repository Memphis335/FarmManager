import 'package:farm_manager/core/domain/domain_enums.dart';
import 'package:farm_manager/features/tasks/domain/proof_submission.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('allows submit when every required proof is present', () {
    expect(
      ProofSubmission.validationMessage(
        required: const [ProofType.photo, ProofType.gps],
        hasPhoto: true,
        hasSignature: false,
        hasGps: true,
      ),
      isNull,
    );
  });

  test('names the single missing proof', () {
    expect(
      ProofSubmission.validationMessage(
        required: const [ProofType.photo],
        hasPhoto: false,
        hasSignature: false,
        hasGps: false,
      ),
      'Add a photo before submitting.',
    );
    expect(
      ProofSubmission.validationMessage(
        required: const [ProofType.signature],
        hasPhoto: true,
        hasSignature: false,
        hasGps: true,
      ),
      'Add your signature before submitting.',
    );
    expect(
      ProofSubmission.validationMessage(
        required: const [ProofType.gps],
        hasPhoto: true,
        hasSignature: true,
        hasGps: false,
      ),
      'Capture your location before submitting.',
    );
  });

  test('lists every missing proof in one message', () {
    expect(
      ProofSubmission.validationMessage(
        required: const [ProofType.photo, ProofType.signature, ProofType.gps],
        hasPhoto: false,
        hasSignature: true,
        hasGps: false,
      ),
      'Add the required proof before submitting: a photo and a GPS location.',
    );
    expect(
      ProofSubmission.missing(
        required: const [ProofType.photo, ProofType.photo, ProofType.gps],
        hasPhoto: false,
        hasSignature: false,
        hasGps: false,
      ),
      [ProofType.photo, ProofType.gps],
    );
  });

  test('does not require proof the task did not ask for', () {
    expect(
      ProofSubmission.validationMessage(
        required: const [],
        hasPhoto: false,
        hasSignature: false,
        hasGps: false,
      ),
      isNull,
    );
  });
}
