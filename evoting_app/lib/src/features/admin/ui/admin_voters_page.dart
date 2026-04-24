import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../services/admin_service.dart';
import 'admin_background.dart';

class AdminVotersPage extends ConsumerStatefulWidget {
  const AdminVotersPage({super.key});

  @override
  ConsumerState<AdminVotersPage> createState() => _AdminVotersPageState();
}

class _AdminVotersPageState extends ConsumerState<AdminVotersPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final client = ref.read(supabaseClientProvider);
    final stream = client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .neq('role', 'admin');

    return Scaffold(
      appBar: AppBar(title: const Text('Verify voters')),
      body: AdminBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search voters (name, phone, district)',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: stream,
                  builder: (context, snap) {
                    if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator());

                    final query = _searchCtrl.text.trim().toLowerCase();
                    final voters = snap.data!.where((data) {
                      final name = (data['name'] as String?)?.toLowerCase() ?? '';
                      final phone = (data['phone'] as String?) ?? '';
                      final district = (data['district'] as String?)?.toLowerCase() ?? '';
                      return query.isEmpty || 
                             name.contains(query) || 
                             phone.contains(query) || 
                             district.contains(query);
                    }).toList();

                    if (voters.isEmpty) {
                      return const Center(child: Text('No voters found.'));
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: voters.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final data = voters[index];
                        final id = data['id'].toString();
                        final isVerified = (data['is_verified'] as bool?) ?? false;
                        
                        final name = (data['name'] as String?)?.isNotEmpty == true 
                            ? data['name'] as String 
                            : (data['phone'] as String?)?.isNotEmpty == true
                                ? 'Phone: ${data['phone']}'
                                : 'ID: ${id.substring(0, 8)}...';

                        return Card(
                          color: isVerified ? Colors.green.withOpacity(0.05) : Colors.white10,
                          child: ListTile(
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              'District: ${data['district'] ?? 'Not set'}\n'
                              'Phone: ${data['phone'] ?? 'Unknown'}',
                            ),
                            trailing: ElevatedButton(
                              onPressed: () async {
                                final service = ref.read(adminServiceProvider);
                                if (isVerified) {
                                  await service.verifyVoter(voterId: id, isVerified: false);
                                } else {
                                  await service.verifyVoter(voterId: id, isVerified: true);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isVerified ? Colors.grey : Colors.blue,
                              ),
                              child: Text(isVerified ? 'Unverify' : 'Verify'),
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
        ),
      ),
    );
  }
}
