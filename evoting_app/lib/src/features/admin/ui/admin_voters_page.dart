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
    final accent = const Color(0xFF00F2FF);
    final stream = client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .neq('role', 'admin');

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        title: const Text('IDENTITY VERIFICATION', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14, color: Colors.white)),
        backgroundColor: const Color(0xFF020617),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Industrial Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'SEARCH VOTERS...',
                    hintStyle: const TextStyle(color: Colors.white24, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1),
                    prefixIcon: Icon(Icons.search_rounded, color: accent, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('Error: ${snap.error}', style: const TextStyle(color: Colors.redAccent)));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());

                  final query = _searchCtrl.text.trim().toLowerCase();
                  final voters = snap.data!.where((data) {
                    final name = (data['name'] as String?)?.toLowerCase() ?? '';
                    final phone = (data['phone'] as String?) ?? '';
                    final district = (data['district'] as String?)?.toLowerCase() ?? '';
                    return query.isEmpty || name.contains(query) || phone.contains(query) || district.contains(query);
                  }).toList();

                  if (voters.isEmpty) {
                    return const Center(child: Text('NO IDENTITIES FOUND', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, letterSpacing: 1, fontSize: 12)));
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    itemCount: voters.length,
                    physics: const BouncingScrollPhysics(),
                    itemBuilder: (context, index) {
                      final data = voters[index];
                      final id = data['id'].toString();
                      final isVerified = (data['is_verified'] as bool?) ?? false;
                      final name = (data['name'] as String?) ?? 'UNKNOWN IDENTITY';
                      
                      return _buildVoterActionCard(
                        context, 
                        name: name,
                        district: data['district'] ?? 'UNASSIGNED',
                        phone: data['phone'] ?? 'NO CONTACT',
                        isVerified: isVerified,
                        onVerify: () => _toggleVerification(id, !isVerified),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoterActionCard(BuildContext context, {
    required String name,
    required String district,
    required String phone,
    required bool isVerified,
    required VoidCallback onVerify,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isVerified ? Colors.green.withOpacity(0.1) : Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(name.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                    const SizedBox(width: 8),
                    if (isVerified) const Icon(Icons.verified_rounded, color: Colors.green, size: 14),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(4)),
                      child: Text(district.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                    ),
                    const SizedBox(width: 8),
                    Text(phone, style: const TextStyle(color: Colors.white24, fontSize: 11, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          
          // Action Buttons: Green Tick / Red X
          InkWell(
            onTap: onVerify,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isVerified ? Colors.redAccent.withOpacity(0.1) : Colors.greenAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isVerified ? Icons.close_rounded : Icons.check_rounded, 
                color: isVerified ? Colors.redAccent : Colors.greenAccent, 
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleVerification(String voterId, bool status) async {
    try {
      final service = ref.read(adminServiceProvider);
      await service.verifyVoter(voterId: voterId, isVerified: status);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update: $e')));
    }
  }
}
