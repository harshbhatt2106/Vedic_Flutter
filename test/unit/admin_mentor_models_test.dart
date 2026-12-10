import 'package:flutter_test/flutter_test.dart';
import 'package:vedicvivah_mobile/features/admin/data/models/admin_mentor_models.dart';

void main() {
  test('parses the actual country lookup DTO', () {
    final option = AdminLocationOption.fromJson({
      'countryId': 12,
      'countryName': 'India',
      'isActive': true,
    });
    expect(option.id, 12);
    expect(option.name, 'India');
  });

  test('parses the actual state lookup DTO', () {
    final option = AdminLocationOption.fromJson({
      'stateId': 24,
      'countryId': 12,
      'stateName': 'Gujarat',
      'isActive': true,
    });
    expect(option.id, 24);
    expect(option.name, 'Gujarat');
  });

  test('parses the actual city lookup DTO', () {
    final option = AdminLocationOption.fromJson({
      'cityId': 360,
      'stateId': 24,
      'cityName': 'Vadodara',
      'isActive': true,
    });
    expect(option.id, 360);
    expect(option.name, 'Vadodara');
  });

  test('preserves generic option JSON compatibility', () {
    final option = AdminLocationOption.fromJson({'id': '12', 'name': 'Gujarat'});
    expect(option.id, 12);
    expect(option.name, 'Gujarat');
  });

  test('parses mentor location with optional parent values', () {
    final location = AdminMentorLocation.fromJson({
      'countryId': 1,
      'countryName': 'India',
      'stateId': 2,
      'stateName': 'Gujarat',
      'cityId': 3,
      'cityName': 'Vadodara',
    });
    expect(location.countryId, 1);
    expect(location.stateName, 'Gujarat');
    expect(location.cityName, 'Vadodara');
  });

  test('parses assigned member list records', () {
    final member = AdminAssignedMember.fromJson({
      'userId': 'member-1',
      'firstName': 'Mira',
      'lastName': 'Shah',
      'mobileNumber': '9876543210',
      'email': 'mira@example.com',
      'userName': 'mira.shah',
      'assignedAtUtc': '2026-11-13T08:30:00Z',
      'isActive': true,
    });
    expect(member.displayName, 'Mira Shah');
    expect(member.userName, 'mira.shah');
    expect(member.isActive, isTrue);
    expect(member.assignedAtUtc, isNotNull);
  });
}
