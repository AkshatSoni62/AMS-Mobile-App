import 'dart:async';


import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/organization.dart';
import '../../../data/models/person_ref.dart';
import '../../../data/repositories/organization_repository.dart';
import '../../auth/viewmodels/auth_viewmodel.dart';

final organizationRepositoryProvider =
    Provider<OrganizationRepository>((ref) => OrganizationRepository());

/// Live list of organizations.
final organizationsProvider = StreamProvider<List<Organization>>((ref) {
  return ref.watch(organizationRepositoryProvider).watchOrganizations();
});

/// Org Admin names of one organization (pass the organization id).
final organizationAdminsProvider =
    FutureProvider.autoDispose.family<List<String>, String>((ref, orgId) {
  return ref.read(organizationRepositoryProvider).fetchAdminNames(orgId);
});

/// Result of "Add organization".
class CreateOrgResult {
  const CreateOrgResult({this.error, this.emailSent = false});
  final String? error; // null = organization was created
  final bool emailSent;
}

/// Add / edit / activate / deactivate. State = "is saving".
final organizationActionsProvider =
    NotifierProvider<OrganizationActions, bool>(OrganizationActions.new);

class OrganizationActions extends Notifier<bool> {
  @override
  bool build() => false;

  OrganizationRepository get _repo => ref.read(organizationRepositoryProvider);

  Future<CreateOrgResult> create({
    required String name,
    required String contactEmail,
    required String contactNumber,
    required String address,
    required String adminName,
    required String adminEmail,
    required String adminPhone,
  }) async {
    final s = ref.read(authViewModelProvider).session;
    if (s == null) return const CreateOrgResult(error: 'You are not signed in.');

    state = true;
    try {
      final sent = await _repo
          .createWithAdmin(
            name: name.trim(),
            contactEmail: contactEmail.trim(),
            contactNumber: contactNumber.replaceAll(' ', ''),
            address: address.trim(),
            adminName: adminName.trim(),
            adminEmail: adminEmail,
            adminPhone: adminPhone.replaceAll(' ', ''),
            createdBy: PersonRef(uid: s.uid, name: s.name, role: s.role),
          )
          .timeout(const Duration(seconds: 30));
      return CreateOrgResult(emailSent: sent);
    } on TimeoutException {
      return const CreateOrgResult(
          error: 'No internet connection. Please try again.');
    } on FirebaseAuthException catch (e) {
      return CreateOrgResult(error: _authMessage(e.code));
    } on FirebaseException catch (e) {
      return CreateOrgResult(error: _firestoreMessage(e.code));
    } catch (_) {
      return const CreateOrgResult(
          error: 'Something went wrong. Please try again.');
    } finally {
      state = false;
    }
  }

  Future<String?> save(
    String id, {
    required String name,
    required String contactEmail,
    required String contactNumber,
    required String address,
  }) {
    return _run(() => _repo.update(
          id,
          name: name.trim(),
          contactEmail: contactEmail.trim(),
          contactNumber: contactNumber.replaceAll(' ', ''),
          address: address.trim(),
        ));
  }

  Future<String?> setStatus(String id, String status) {
    return _run(() => _repo.setStatus(id, status));
  }

  Future<String?> _run(Future<void> Function() action) async {
    state = true;
    try {
      await action().timeout(const Duration(seconds: 10));
      return null;
    } on TimeoutException {
      return 'No internet connection. Please try again.';
    } on FirebaseException catch (e) {
      return _firestoreMessage(e.code);
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      state = false;
    }
  }

  String _firestoreMessage(String code) => code == 'permission-denied'
      ? 'You do not have permission to do this.'
      : 'Could not save ($code).';

  String _authMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account with this admin email already exists.';
      case 'invalid-email':
        return 'Enter a valid admin email address.';
      case 'network-request-failed':
        return 'No internet connection. Please try again.';
      default:
        return 'Could not create the admin account ($code).';
    }
  }
}
