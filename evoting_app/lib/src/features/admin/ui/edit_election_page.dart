import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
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
  List<String> _districtIds = [];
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
    List<String>? districtIds,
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
    if (_stateId != null) {
      final stateRegion = IndiaRegionsService.getStateById(_stateId!);
      if (stateRegion != null && stateRegion.districts.isNotEmpty) {
        if (districtIds != null && districtIds.isNotEmpty) {
          _districtIds = List<String>.from(districtIds);
        } else if (district != null) {
          final matched = stateRegion.districts.firstWhere(
            (d) => d.name == district,
            orElse: () => stateRegion.districts.first,
          ).id;
          _districtIds = [matched];
        }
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
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFBC00FF),
            onPrimary: Colors.white,
            surface: Color(0xFF1E1E24),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (!mounted || date == null) return null;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFBC00FF),
            onPrimary: Colors.white,
            surface: Color(0xFF1E1E24),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (!mounted || time == null) return null;

    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    if (!_startTime.isBefore(_endTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Start time must be before end time.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    if (_districtIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least one district is required.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final state = IndiaRegionsService.getStateById(_stateId!);
      final primaryDistrictId = _districtIds.first;
      final primaryDistrict = state?.districts.firstWhere(
        (d) => d.id == primaryDistrictId,
        orElse: () => state.districts.first,
      );
      final svc = ref.read(adminServiceProvider);
      await svc.updateElection(
        electionId: widget.electionId,
        draft: AdminElectionDraft(
          title: _nameCtrl.text,
          stateId: _stateId!,
          district: primaryDistrict?.name ?? primaryDistrictId,
          districtId: primaryDistrictId,
          districtIds: _districtIds,
          description: _descCtrl.text,
          startTime: _startTime,
          endTime: _endTime,
          isActive: _isActive,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Election updated.'), backgroundColor: Color(0xFFBC00FF)));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatError(e)), backgroundColor: Colors.redAccent));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white60, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withOpacity(0.03),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFBC00FF)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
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

    final customAppBar = AppBar(
      title: const Text(
        'Edit election',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
    );

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)))),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text(
                'Cannot determine your role from profiles.\nError: ${roleAsync.error}',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      );
    }

    if (role != UserRole.admin) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text(
                'You are not authorized to edit elections.',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      );
    }

    Widget form() {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: AdminBackground(
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.02),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withOpacity(0.05)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _nameCtrl,
                              style: const TextStyle(color: Colors.white),
                              decoration: _inputDecoration('Title'),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Title is required'
                                  : null,
                            ),
                            const SizedBox(height: 20),
                            DropdownButtonFormField<String>(
                              dropdownColor: const Color(0xFF1E1E24),
                              style: const TextStyle(color: Colors.white),
                              value: states.any((s) => s.id == _stateId)
                                  ? _stateId
                                  : null,
                              isExpanded: true,
                              decoration: _inputDecoration('State'),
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
                                      _districtIds.clear();
                                    }),
                            ),
                            const SizedBox(height: 20),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('District Constituencies', style: TextStyle(color: Colors.white60, fontSize: 14)),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.03),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                                  ),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: districts.map((d) {
                                      final isSelected = _districtIds.contains(d.id);
                                      return FilterChip(
                                        label: Text(d.name, style: TextStyle(fontSize: 13, color: isSelected ? Colors.black : Colors.white70)),
                                        selected: isSelected,
                                        selectedColor: const Color(0xFFBC00FF),
                                        backgroundColor: Colors.white.withOpacity(0.05),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.transparent)),
                                        showCheckmark: false,
                                        onSelected: _busy ? null : (selected) {
                                          setState(() {
                                            if (selected) {
                                              _districtIds.add(d.id);
                                            } else {
                                              _districtIds.remove(d.id);
                                            }
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: _descCtrl,
                              style: const TextStyle(color: Colors.white),
                              decoration: _inputDecoration('Description (optional)'),
                              minLines: 3,
                              maxLines: 5,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.02),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withOpacity(0.05)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Active', style: TextStyle(color: Colors.white, fontSize: 16)),
                                Switch.adaptive(
                                  value: _isActive,
                                  activeColor: const Color(0xFFBC00FF),
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _isActive = v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Status: $_status',
                              style: const TextStyle(color: Colors.white54, fontSize: 13),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Divider(color: Colors.white12),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Start time', style: TextStyle(color: Colors.white)),
                              subtitle: Text(_fmtDate(_startTime), style: const TextStyle(color: Colors.white54)),
                              trailing: const Icon(Icons.calendar_today, color: Colors.white54),
                              onTap: _busy
                                  ? null
                                  : () async {
                                      final picked = await _pickDateTime(_startTime);
                                      if (picked != null) {
                                        setState(() => _startTime = picked);
                                      }
                                    },
                            ),
                            const Divider(color: Colors.white12),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('End time', style: TextStyle(color: Colors.white)),
                              subtitle: Text(_fmtDate(_endTime), style: const TextStyle(color: Colors.white54)),
                              trailing: const Icon(Icons.calendar_today, color: Colors.white54),
                              onTap: _busy
                                  ? null
                                  : () async {
                                      final picked = await _pickDateTime(_endTime);
                                      if (picked != null) {
                                        setState(() => _endTime = picked);
                                      }
                                    },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFBC00FF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Save changes',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                      ),
                      const SizedBox(height: 40),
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
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: customAppBar,
          body: const AdminBackground(
            child: SafeArea(child: Center(child: Text('Election not found.', style: TextStyle(color: Colors.white)))),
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
          districtIds: election.districtIds,
        );
        if (mounted) setState(() {});
      });
      return form();
    }

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ref
          .read(supabaseClientProvider)
          .from('elections')
          .stream(primaryKey: ['id'])
          .eq('id', widget.electionId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            extendBodyBehindAppBar: true,
            appBar: customAppBar,
            body: const AdminBackground(
              child: Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF))),
            ),
          );
        }
        if (snap.data!.isEmpty) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            extendBodyBehindAppBar: true,
            appBar: customAppBar,
            body: const AdminBackground(
              child: Center(child: Text('Election not found.', style: TextStyle(color: Colors.white))),
            ),
          );
        }
        final data = snap.data!.first;
        final startTimeStr = data['start_time'] ?? data['start_date'];
        final endTimeStr = data['end_time'] ?? data['end_date'];
        
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _initFromValues(
            title: (data['title'] as String?) ?? widget.electionId,
            description: data['description'] as String?,
            state: data['state'] as String?,
            district: data['district'] as String?,
            status: (data['status'] as String?) ?? 'draft',
            isActive:
                (data['is_active'] as bool?) ??
                (data['is_enabled'] as bool?) ??
                true,
            startTime: startTimeStr != null ? DateTime.parse(startTimeStr) : null,
            endTime: endTimeStr != null ? DateTime.parse(endTimeStr) : null,
            districtIds: (data['district_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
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
