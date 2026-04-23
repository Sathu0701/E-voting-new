import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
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

  Future<void> _setVerified(
    BuildContext context,
    WidgetRef ref, {
    required String uid,
    required bool isVerified,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isVerified ? 'Verify voter?' : 'Unverify voter?'),
        content: Text(
          isVerified
              ? 'This will allow the voter to view active elections and vote.'
              : 'This will block the voter from voting until verified again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isVerified ? 'Verify' : 'Unverify'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await ref
          .read(adminServiceProvider)
          .verifyVoter(voterId: uid, isVerified: isVerified);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isVerified ? 'Voter verified.' : 'Voter unverified.'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verify voters')),
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator())),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verify voters')),
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Cannot determine your role from Firestore.\nError: ${roleAsync.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (role != UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verify voters')),
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text('You are not authorized to verify voters.'),
            ),
          ),
        ),
      );
    }

    final stream = ref
        .read(firestoreProvider)
        .collection('users')
        .where('role', isEqualTo: 'voter')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Verify voters')),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text('Error: ${snap.error}'));
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final query = _searchCtrl.text.trim().toLowerCase();

                  final voters =
                      snap.data!.docs
                          .map((d) {
                            final data = d.data();
                            final isVerified =
                                (data['isVerified'] as bool?) ??
                                (data['verified'] as bool?) ??
                                false;
                            final email = (data['email'] as String?) ?? '';
                            final name = (data['name'] as String?) ?? '';
                            final district =
                                (data['district'] as String?) ?? '';
                            final phone = (data['phone'] as String?) ?? '';
                            final aadhaarMasked =
                                (data['aadhaarMasked'] as String?) ?? '';
                            final verifiedBy =
                                (data['verifiedBy'] as String?) ?? '';
                            final verifiedAt = data['verifiedAt'];
                            final verifiedAtText = verifiedAt is Timestamp
                                ? verifiedAt.toDate().toIso8601String()
                                : null;

                            final haystack = '${d.id} $email $name $district'
                                .toLowerCase();
                            final matches =
                                query.isEmpty || haystack.contains(query);
                            return (
                              d,
                              isVerified,
                              email,
                              name,
                              district,
                              phone,
                              aadhaarMasked,
                              verifiedBy,
                              verifiedAtText,
                              matches,
                            );
                          })
                          .where((t) => t.$10)
                          .toList(growable: false)
                        ..sort((a, b) {
                          // Pending first, then by name/email.
                          if (a.$2 != b.$2) return a.$2 ? 1 : -1;
                          final aKey = (a.$4.isNotEmpty ? a.$4 : a.$3)
                              .toLowerCase();
                          final bKey = (b.$4.isNotEmpty ? b.$4 : b.$3)
                              .toLowerCase();
                          return aKey.compareTo(bKey);
                        });

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: voters.length + 1,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return TextField(
                          controller: _searchCtrl,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            labelText: 'Search voters (name, email, district)',
                          ),
                          onChanged: (_) => setState(() {}),
                        );
                      }

                      final v = voters[i - 1];
                      final d = v.$1;
                      final isVerified = v.$2;
                      final email = v.$3;
                      final name = v.$4.isNotEmpty ? v.$4 : '(no name)';
                      final district = v.$5;
                      final phone = v.$6;
                      final aadhaarMasked = v.$7;
                      final verifiedBy = v.$8;
                      final verifiedAtText = v.$9;

                      final subtitleLines = <String>[
                        if (email.isNotEmpty) 'Email: $email',
                        if (phone.isNotEmpty) 'Phone: $phone',
                        if (aadhaarMasked.isNotEmpty) 'Aadhaar: $aadhaarMasked',
                        if (district.isNotEmpty) 'District: $district',
                        'Status: ${isVerified ? 'verified' : 'pending'}',
                        if (isVerified && verifiedAtText != null)
                          'Verified at: $verifiedAtText',
                        if (isVerified && verifiedBy.isNotEmpty)
                          'Verified by: $verifiedBy',
                      ];

                      return Card(
                        child: ListTile(
                          title: Text(name),
                          subtitle: Text(subtitleLines.join('\n')),
                          isThreeLine: true,
                          trailing: FilledButton(
                            onPressed: () => _setVerified(
                              context,
                              ref,
                              uid: d.id,
                              isVerified: !isVerified,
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
          ),
        ),
      ),
    );
  }
}
