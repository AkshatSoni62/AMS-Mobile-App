import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/user_session.dart';
import 'constants.dart';

/// Wrap the signed-in screen with this. The first time an Asset Manager or
/// Employee opens the app, it changes members/{uid}.hasLoggedIn from
/// false to true. After that it does nothing (logging out changes nothing).
class FirstLoginTracker extends StatefulWidget {
  const FirstLoginTracker(
      {super.key, required this.session, required this.child});

  final UserSession session;
  final Widget child;

  @override
  State<FirstLoginTracker> createState() => _FirstLoginTrackerState();
}

class _FirstLoginTrackerState extends State<FirstLoginTracker> {
  @override
  void initState() {
    super.initState();
    _markFirstLogin();
  }

  Future<void> _markFirstLogin() async {
    final s = widget.session;
    final orgId = s.orgId;
    if (orgId == null) return;
    if (s.role != Roles.assetManager && s.role != Roles.employee) return;

    try {
      final ref = FirebaseFirestore.instance
          .collection(Collections.organizations)
          .doc(orgId)
          .collection(Collections.members)
          .doc(s.uid);
      final snap = await ref.get();
      if (snap.data()?['hasLoggedIn'] == false) {
        await ref.update({'hasLoggedIn': true});
      }
    } catch (_) {
      // Not important enough to bother the user; tries again next launch.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
