import '../data/business_repository.dart';
import '../data/models/business_model.dart';
import '../data/models/employee_member.dart';

class BusinessService {
  BusinessService(this._repository);

  final BusinessRepository _repository;

  Future<List<BusinessModel>> listBusinesses(String userId) {
    return _repository.fetchBusinessesForUser(userId);
  }

  Future<List<EmployeeMember>> listEmployees(String businessId) {
    return _repository.fetchMembers(businessId);
  }

  Future<String> createBusiness({required String name, String? logoUrl}) {
    return _repository.createBusiness(name: name, logoUrl: logoUrl);
  }

  Future<void> deactivateMember(String membershipId) {
    return _repository.deactivateMember(membershipId);
  }

  Future<void> reactivateMember(String membershipId) {
    return _repository.reactivateMember(membershipId);
  }
}
