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
}
