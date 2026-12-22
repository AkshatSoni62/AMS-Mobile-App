import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../viewmodels/member_viewmodel.dart';

/// Org Admin adds an Asset Manager or an Employee to the organization.
/// The new user gets an email to set their own password.
class OrgUserFormScreen extends ConsumerStatefulWidget {
  const OrgUserFormScreen({
    super.key,
    this.initialRole = Roles.employee,
    this.employeesOnly = false, // true for the Asset Manager
  });

  final String initialRole;
  final bool employeesOnly;

  @override
  ConsumerState<OrgUserFormScreen> createState() => _OrgUserFormScreenState();
}

class _OrgUserFormScreenState extends ConsumerState<OrgUserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _department = TextEditingController();
  final _designation = TextEditingController();
  late String _role = widget.initialRole;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _department, _designation]) {
      c.dispose();
    }
    super.dispose();
  }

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

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final result = await ref.read(memberActionsProvider.notifier).add(
          role: _role,
          name: _name.text,
          email: _email.text,
          phone: _phone.text,
          department: _department.text,
          designation: _designation.text,
        );

    if (result.error != null) {
      messenger.showSnackBar(SnackBar(content: Text(result.error!)));
      return;
    }
    navigator.pop();
    final message = result.invitedExisting
        ? 'Existing user found. Invitation sent — they will join after accepting.'
        : (result.emailSent
            ? 'User added. A set-password email was sent.'
            : 'User added, but the email could not be sent. '
                'Ask them to use "Forgot password".');
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(memberActionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Add user')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Please enter a name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: _validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Phone number (optional)'),
              validator: _validatePhone,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role'),
              items: [
                const DropdownMenuItem(
                    value: Roles.employee, child: Text('Employee')),
                if (!widget.employeesOnly)
                  const DropdownMenuItem(
                      value: Roles.assetManager, child: Text('Asset Manager')),
              ],
              onChanged: (v) => setState(() => _role = v ?? _role),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _department,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Department (optional)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _designation,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Designation (optional)'),
            ),
            const SizedBox(height: 8),
            Text(
              'The user ID is generated automatically. The user will get an '
              'email to set their password.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: saving ? null : _save,
              child: saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Add user'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: saving ? null : () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
