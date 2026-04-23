import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/regions/india_region_models.dart';
import '../../../core/services/india_regions_service.dart';
import '../../../core/utils/error_utils.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';
import 'admin_background.dart';

class EditElectionPage extends ConsumerStatefulWidget {
  const EditElectionPage({super.key, required this.electionId});

  final String electionId;

  @override
  ConsumerState<EditElectionPage> createState() => _EditElectionPageState();
}

class _EditElectionPageState extends ConsumerState<EditElectionPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String? _stateId;
  String? _districtId;
  String _status = 'draft';
  bool _isActive = true;
  DateTime _startTime = DateTime.now().add(const Duration(minutes: 5));
  DateTime _endTime = DateTime.now().add(const Duration(days: 1));
  bool _busy = false;
  bool _initialized = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _initFromValues({
    required String title,
    required String? description,
    required String? state,
    required String? district,
    required String status,
    required bool isActive,
    required DateTime? startTime,
    required DateTime? endTime,
  }) {
    if (_initialized) return;
    _initialized = true;

    _nameCtrl.text = title;
    _descCtrl.text = description ?? '';
    final stateMatch = state == null
        ? null
        : IndiaRegionsService.stateIdFromName(state);
    _stateId =
        stateMatch ??
        (IndiaRegionsService.getStates().isNotEmpty
            ? IndiaRegionsService.getStates().first.id
            : null);
    if (_stateId != null && district != null) {
      final stateRegion = IndiaRegionsService.getStateById(_stateId!);
      if (stateRegion != null && stateRegion.districts.isNotEmpty) {
        _districtId = stateRegion.districts
            .firstWhere(
              (d) => d.name == district,
              orElse: () => stateRegion.districts.first,
            )
            .id;
      }
    }
    _status = status;
    _isActive = isActive;
    _startTime = startTime ?? DateTime.now().add(const Duration(minutes: 5));
    _endTime = endTime ?? DateTime.now().add(const Duration(days: 1));
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted || date == null) return null;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || time == null) return null;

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
    if (_stateId == null || _districtId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('State and district are required.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final state = IndiaRegionsService.getStateById(_stateId!);
      final district = state?.districts.firstWhere(
        (d) => d.id == _districtId,
        orElse: () => state.districts.first,
      );
      final svc = ref.read(adminServiceProvider);
      await svc.updateElection(
        electionId: widget.electionId,
        draft: AdminElectionDraft(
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

      await ref
          .read(firestoreProvider)
          .doc('elections/${widget.electionId}')
          .set({
            'country': 'India',
            'stateId': _stateId,
            'state': state?.name,
          }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Election updated.')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatError(e))));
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
    final districts = state?.districts ?? const <IndiaDistrictRegion>[];

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit election')),
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator())),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit election')),
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text(
                'Cannot determine your role from Firestore.\nError: ${roleAsync.error}',
              ),
            ),
          ),
        ),
      );
    }

    if (role != UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit election')),
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text('You are not authorized to edit elections.'),
            ),
          ),
        ),
      );
    }

    Widget form() {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit election')),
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
                            : (v) => setState(() {
                                _stateId = v;
                                _districtId = null;
                              }),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: districts.any((d) => d.id == _districtId)
                            ? _districtId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'District',
                        ),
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
                      TextFormField(
                        controller: _descCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                        ),
                        minLines: 2,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        value: _isActive,
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _isActive = v),
                        title: const Text('Active'),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Status: $_status',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        title: const Text('Start time'),
                        subtitle: Text(_fmtDate(_startTime)),
                        trailing: const Icon(Icons.calendar_today),
                        onTap: _busy
                            ? null
                            : () async {
                                final picked = await _pickDateTime(_startTime);
                                if (picked != null) {
                                  setState(() => _startTime = picked);
                                }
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
                                if (picked != null) {
                                  setState(() => _endTime = picked);
                                }
                              },
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Save changes'),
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

    if (kDemoMode) {
      final election = ref.watch(demoElectionProvider(widget.electionId));
      if (election == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Edit election')),
          body: const AdminBackground(
            child: SafeArea(child: Center(child: Text('Election not found.'))),
          ),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _initFromValues(
          title: election.name,
          description: election.description,
          state: 'Karnataka',
          district: election.district,
          status: election.status,
          isActive: true,
          startTime: election.startsAt,
          endTime: election.endsAt,
        );
        if (mounted) setState(() {});
      });
      return form();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref
          .read(firestoreProvider)
          .doc('elections/${widget.electionId}')
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Edit election')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final data = snap.data!.data();
        if (data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Edit election')),
            body: const Center(child: Text('Election not found.')),
          );
        }
        final startTime = data['startTime'] ?? data['startDate'];
        final endTime = data['endTime'] ?? data['endDate'];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _initFromValues(
            title: (data['title'] as String?) ?? widget.electionId,
            description: data['description'] as String?,
            state: data['state'] as String?,
            district: data['district'] as String?,
            status: (data['status'] as String?) ?? 'draft',
            isActive:
                (data['isActive'] as bool?) ??
                (data['isEnabled'] as bool?) ??
                true,
            startTime: startTime is Timestamp ? startTime.toDate() : null,
            endTime: endTime is Timestamp ? endTime.toDate() : null,
          );
          if (mounted) setState(() {});
        });
        return form();
      },
    );
  }
}

String _fmtDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
