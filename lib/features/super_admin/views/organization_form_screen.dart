import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/organization.dart';
import '../viewmodels/organization_viewmodel.dart';

/// Add an organization, or edit one when [organization] is given.
/// Only the ADD form also asks for the first Org Admin.
class OrganizationFormScreen extends ConsumerStatefulWidget {
  const OrganizationFormScreen({super.key, this.organization});

  final Organization? organization;

  @override
  ConsumerState<OrganizationFormScreen> createState() =>
      _OrganizationFormScreenState();
}

class _OrganizationFormScreenState
    extends ConsumerState<OrganizationFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  final _adminName = TextEditingController();
  final _adminEmail = TextEditingController();
  final _adminPhone = TextEditingController();

  bool get _isEdit => widget.organization != null;

  @override
  void initState() {
    super.initState();
    final o = widget.organization;
    _name = TextEditingController(text: o?.name ?? '');
    _email = TextEditingController(text: o?.contactEmail ?? '');
    _phone = TextEditingController(text: o?.contactNumber ?? '');
    _address = TextEditingController(text: o?.address ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _name, _email, _phone, _address, _adminName, _adminEmail, _adminPhone,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, String message) =>
      (v ?? '').trim().isEmpty ? message : null;

  String? _validateEmail(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Please enter an email';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Enter a valid email';
    }
    return null;
  }

  // Optional. If typed: 10-13 digits, optional + at the start.
  String? _validatePhone(String? v) {
    final value = (v ?? '').replaceAll(' ', '');
    if (value.isEmpty) return null;
    if (!RegExp(r'^\+?[0-9]{10,13}$').hasMatch(value)) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final actions = ref.read(organizationActionsProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    if (_isEdit) {
      final error = await actions.save(
        widget.organization!.id,
        name: _name.text,
        contactEmail: _email.text,
        contactNumber: _phone.text,
        address: _address.text,
      );
      if (!mounted) return;
      if (error == null) {
        Navigator.of(context).pop();
        messenger.showSnackBar(
            const SnackBar(content: Text('Organization updated')));
      } else {
        messenger.showSnackBar(SnackBar(content: Text(error)));
      }
      return;
    }

    final result = await actions.create(
      name: _name.text,
      contactEmail: _email.text,
      contactNumber: _phone.text,
      address: _address.text,
      adminName: _adminName.text,
      adminEmail: _adminEmail.text,
      adminPhone: _adminPhone.text,
    );
    if (!mounted) return;
    if (result.error != null) {
      messenger.showSnackBar(SnackBar(content: Text(result.error!)));
      return;
    }
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(
      content: Text(result.emailSent
          ? 'Organization created. A set-password email was sent to the admin.'
          : 'Organization created, but the email could not be sent. '
              'The admin can use "Forgot password" on the login screen.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(organizationActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit organization' : 'Add organization'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _name,
                enabled: !saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Organization name',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
                validator: (v) => _required(v, 'Please enter the name'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                enabled: !saving,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Contact email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                enabled: !saving,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact number (optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: _validatePhone,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                enabled: !saving,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),

              // ---- First Org Admin: only when adding ----
              if (!_isEdit) ...[
                const SizedBox(height: 28),
                Text('First Organization Admin',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                const Text(
                    'They get an email to set their password and then sign in.'),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _adminName,
                  enabled: !saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Admin full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => _required(v, 'Please enter the admin name'),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _adminEmail,
                  enabled: !saving,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Admin email',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                  validator: _validateEmail,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _adminPhone,
                  enabled: !saving,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Admin phone (optional)',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: _validatePhone,
                ),
              ],

              const SizedBox(height: 28),
              FilledButton(
                onPressed: saving ? null : _save,
                child: saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? 'Save changes' : 'Create organization'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
