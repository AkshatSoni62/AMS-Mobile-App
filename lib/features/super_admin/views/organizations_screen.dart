import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/status_pill.dart';
import '../../../data/models/organization.dart';
import '../viewmodels/organization_viewmodel.dart';
import 'organization_details_screen.dart';
import 'organization_form_screen.dart';

enum _StatusFilter { all, active, inactive }

/// List of organizations with search box and Active / Inactive filter.
class OrganizationsScreen extends ConsumerStatefulWidget {
  const OrganizationsScreen({super.key, this.initialFilter = 'all'});

  /// Filter to select when opened from the dashboard: all | active | inactive.
  final String initialFilter;

  @override
  ConsumerState<OrganizationsScreen> createState() =>
      _OrganizationsScreenState();
}

class _OrganizationsScreenState extends ConsumerState<OrganizationsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  late _StatusFilter _filter = _parseFilter(widget.initialFilter);

  _StatusFilter _parseFilter(String value) {
    if (value == 'active') return _StatusFilter.active;
    if (value == 'inactive') return _StatusFilter.inactive;
    return _StatusFilter.all;
  }

  @override
  void didUpdateWidget(covariant OrganizationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      _filter = _parseFilter(widget.initialFilter);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // Keep only the organizations that match the search text and the filter.
  List<Organization> _applyFilters(List<Organization> all) {
    final q = _query.trim().toLowerCase();
    return all.where((o) {
      if (_filter == _StatusFilter.active && !o.isActive) return false;
      if (_filter == _StatusFilter.inactive && o.isActive) return false;
      if (q.isEmpty) return true;
      return o.name.toLowerCase().contains(q) ||
          o.orgCode.toLowerCase().contains(q) ||
          o.contactEmail.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final orgsAsync = ref.watch(organizationsProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const OrganizationFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add organization'),
      ),
      body: Column(
        children: [
          // ---- Search box ----
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search by name, ID or email',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),

          // ---- Filter chips ----
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final f in _StatusFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        f == _StatusFilter.all
                            ? 'All'
                            : f == _StatusFilter.active
                                ? 'Active'
                                : 'Inactive',
                      ),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),

          // ---- The list ----
          Expanded(
            child: orgsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load organizations.\n$e',
                      textAlign: TextAlign.center),
                ),
              ),
              data: (all) {
                if (all.isEmpty) {
                  return const Center(child: Text('No organizations yet.'));
                }
                final orgs = _applyFilters(all);
                if (orgs.isEmpty) {
                  return const Center(child: Text('No organizations match.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: orgs.length,
                  itemBuilder: (context, i) {
                    final org = orgs[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(org.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            '${org.orgCode}\n${org.contactEmail}'),
                        isThreeLine: true,
                        trailing: StatusPill(active: org.isActive),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                OrganizationDetailsScreen(orgId: org.id),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
