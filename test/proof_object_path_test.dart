import 'package:farm_manager/features/tasks/domain/proof_object_path.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const business = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const task = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1';
  const employee = '22222222-2222-4222-8222-222222222222';

  test('builds a business-task-employee path and keeps the object key', () {
    final fileName = ProofObjectPath.proofFileName(
      id: 'file-1',
      kind: ProofObjectPath.photoKind,
      hint: '/tmp/fence.JPEG',
    );
    expect(fileName, 'file-1.jpg');
    expect(ProofObjectPath.contentTypeFor(fileName), 'image/jpeg');

    final key = ProofObjectPath.build(
      businessId: business,
      taskId: task,
      employeeId: employee,
      kind: ProofObjectPath.photoKind,
      fileName: fileName,
    );
    expect(key, '$business/$task/$employee/photo/file-1.jpg');
    expect(ProofObjectPath.keyFromStored(key), key);
  });

  test('signature uploads default to png', () {
    final fileName = ProofObjectPath.proofFileName(
      id: 'sig',
      kind: ProofObjectPath.signatureKind,
    );
    expect(fileName, 'sig.png');
    expect(ProofObjectPath.contentTypeFor(fileName), 'image/png');
  });

  test('extracts the object key from a legacy public or signed URL', () {
    const key = '$business/$task/$employee/signature/sig.png';
    expect(
      ProofObjectPath.keyFromStored(
        'http://localhost:54321/storage/v1/object/public/task-proofs/$key',
      ),
      key,
    );
    expect(
      ProofObjectPath.keyFromStored(
        'https://example.supabase.co/storage/v1/object/sign/task-proofs/$key?token=abc',
      ),
      key,
    );
    expect(ProofObjectPath.keyFromStored('task-proofs/$key'), key);
    expect(ProofObjectPath.keyFromStored(null), isNull);
    expect(ProofObjectPath.keyFromStored('   '), isNull);
    expect(
      ProofObjectPath.keyFromStored('https://example.com/not-a-proof'),
      isNull,
    );
  });

  test('refuses a path segment that could escape the assignment prefix', () {
    expect(
      () => ProofObjectPath.build(
        businessId: business,
        taskId: '../other',
        employeeId: employee,
        kind: ProofObjectPath.photoKind,
        fileName: 'a.jpg',
      ),
      throwsArgumentError,
    );
  });
}
