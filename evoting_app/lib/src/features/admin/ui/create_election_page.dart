import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/services/india_regions_service.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/error_utils.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import 'admin_background.dart';

class CreateElectionPage extends ConsumerStatefulWidget {
  const CreateElectionPage({super.key});

  @override
  ConsumerState<CreateElectionPage> createState() => _CreateElectionPageState();
}

class _CreateElectionPageState extends ConsumerState<CreateElectionPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _stateId;
  String? _districtId;
  final List<_CandidateDraft> _candidateDrafts = [
    _CandidateDraft(),
    _CandidateDraft(),
  ];

  bool _isActive = true;

  DateTime _startTime = DateTime.now().add(const Duration(minutes: 5));
  DateTime _endTime = DateTime.now().add(const Duration(days: 1));

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final states = IndiaRegionsService.getStates();
    if (states.isNotEmpty) {
      _stateId = states.first.id;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    for (final c in _candidateDrafts) {
      c.dispose();
    }
    super.dispose();
  }

  List<({String displayName, String? party})>? _collectCandidates() {
    final out = <({String displayName, String? party})>[];
    for (final c in _candidateDrafts) {
      final name = c.nameCtrl.text.trim();
      final partyRaw = c.partyCtrl.text.trim();
      final party = partyRaw.isEmpty ? null : partyRaw;

      if (name.isEmpty && party == null) {
        continue;
      }

      if (name.isEmpty) {
        return null;
      }

      out.add((displayName: name, party: party));
    }

    return out;
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted) return null;
    if (date == null) return null;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return null;
    if (time == null) return null;

    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;

    if (!_startTime.isBefore(_endTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Start time must be before end time.')),
      );
      return;
    }

    final candidates = _collectCandidates();
    if (candidates == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Each candidate row with a party must also include a candidate name.',
          ),
        ),
      );
      return;
    }
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add at least one candidate before creating the election.',
          ),
        ),
      );
      return;
    }

    if (_stateId == null || _stateId!.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('State is required.')));
      return;
    }

    if (_districtId == null || _districtId!.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('District is required.')));
      return;
    }

    final state = IndiaRegionsService.getStateById(_stateId!);
    final district = state?.districts.firstWhere(
      (d) => d.id == _districtId,
      orElse: () => state.districts.first,
    );

    setState(() => _busy = true);
    try {
      final svc = ref.read(adminServiceProvider);
      final electionId = await svc.createElection(
        AdminElectionDraft(
          title: _nameCtrl.text,
          stateId: _stateId!,
          district: district?.name ?? _districtId!,
          districtId: _districtId,
          description: _descCtrl.text,
          startTime: _startTime,
          endTime: _endTime,
          isActive: _isActive,
        ),
      );

      await ref.read(firestoreProvider).doc('elections/$electionId').set({
        'country': 'India',
        'stateId': _stateId,
        'state': state?.name,
      }, SetOptions(merge: true));

      for (final c in candidates) {
        await svc.addCandidate(
          electionId: electionId,
          displayName: c.displayName,
          party: c.party,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Election and ${candidates.length} candidate(s) created.',
          ),
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      if (e is FirebaseException &&
          e.plugin == 'cloud_firestore' &&
          e.code == 'permission-denied') {
        final uid = ref.read(firebaseAuthProvider).currentUser?.uid;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Permission denied creating election.\n'
              'This usually means this account is not admin on the server.\n'
              'Fix: set users/{uid}.role="admin" (operator: node firebase/scripts/promote-admin.js --uid <UID>).'
              '${uid == null ? '' : '\nUID: $uid'}',
            ),
            duration: const Duration(seconds: 8),
          ),
        );
      } else {
        messenger.showSnackBar(SnackBar(content: Text(formatError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;
    final states = IndiaRegionsService.getStates();
    final state = _stateId == null
        ? null
        : IndiaRegionsService.getStateById(_stateId!);
    final districts = state?.districts ?? const [];

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Create election')),
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator())),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Create election')),
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Cannot determine your role from Firestore.\n'
                  'Error: ${roleAsync.error}',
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
        appBar: AppBar(title: const Text('Create election')),
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text('You are not authorized to create elections.'),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Create election')),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Title'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Title is required'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: states.any((s) => s.id == _stateId)
                          ? _stateId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'State'),
                      items: states
                          .map(
                            (s) => DropdownMenuItem<String>(
                              value: s.id,
                              child: Text(s.name),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _busy
                          ? null
                          : (v) {
                              setState(() {
                                _stateId = v;
                                _districtId = null;
                              });
                            },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: districts.any((d) => d.id == _districtId)
                          ? _districtId
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'District'),
                      items: districts
                          .map(
                            (d) => DropdownMenuItem<String>(
                              value: d.id,
                              child: Text(d.name),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _busy || state == null
                          ? null
                          : (v) => setState(() => _districtId = v),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      value: _isActive,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _isActive = v),
                      title: const Text('Active'),
                      subtitle: const Text(
                        'If inactive, voters cannot see or vote in this election.',
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                      ),
                      minLines: 2,
                      maxLines: 4,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Candidates',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () {
                                  setState(() {
                                    _candidateDrafts.add(_CandidateDraft());
                                  });
                                },
                          icon: const Icon(Icons.add),
                          label: const Text('Add candidate'),
                        ),
                      ],
                    ),
                    Text(
                      'Add at least one candidate now. You can edit more later from Manage candidates.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(_candidateDrafts.length, (index) {
                      final candidate = _candidateDrafts[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Candidate ${index + 1}'),
                                  IconButton(
                                    tooltip: 'Remove candidate',
                                    onPressed:
                                        _busy || _candidateDrafts.length <= 1
                                        ? null
                                        : () {
                                            setState(() {
                                              final removed = _candidateDrafts
                                                  .removeAt(index);
                                              removed.dispose();
                                            });
                                          },
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                              TextFormField(
                                controller: candidate.nameCtrl,
                                enabled: !_busy,
                                decoration: const InputDecoration(
                                  labelText: 'Candidate name',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: candidate.partyCtrl,
                                enabled: !_busy,
                                decoration: const InputDecoration(
                                  labelText: 'Party (optional)',
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Text(
                      'Status: draft',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    ListTile(
                      title: const Text('Start time'),
                      subtitle: Text(_fmtDate(_startTime)),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: _busy
                          ? null
                          : () async {
                              final picked = await _pickDateTime(_startTime);
                              if (picked == null) return;
                              setState(() => _startTime = picked);
                            },
                    ),
                    const Divider(),
                    ListTile(
                      title: const Text('End time'),
                      subtitle: Text(_fmtDate(_endTime)),
                      trailing: const Icon(Icons.calendar_today),
                      onTap: _busy
                          ? null
                          : () async {
                              final picked = await _pickDateTime(_endTime);
                              if (picked == null) return;
                              setState(() => _endTime = picked);
                            },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateDraft {
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController partyCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    partyCtrl.dispose();
  }
}

String _fmtDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
