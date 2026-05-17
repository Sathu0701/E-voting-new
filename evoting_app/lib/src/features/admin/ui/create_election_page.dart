import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/services/india_regions_service.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/error_utils.dart';
import '../models/admin_models.dart';
import '../services/admin_service.dart';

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
  List<String> _districtIds = [];
  // 'national' | 'state' | 'district'
  String _scope = 'district';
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

    if (_scope != 'national') {
      if (_stateId == null || _stateId!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('State is required.')));
        return;
      }
      if (_scope == 'district' && _districtIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('At least one district is required.')));
        return;
      }
    }

    final state = _scope == 'national' ? null : IndiaRegionsService.getStateById(_stateId ?? '');
    final primaryDistrictId = _districtIds.isNotEmpty ? _districtIds.first : '';
    final primaryDistrict = state?.districts.firstWhere(
      (d) => d.id == primaryDistrictId,
      orElse: () => state.districts.first,
    );

    setState(() => _busy = true);
    try {
      final svc = ref.read(adminServiceProvider);
      final electionId = await svc.createElection(
        AdminElectionDraft(
          title: _nameCtrl.text,
          countryId: 'IN',
          scope: _scope,
          stateId: _stateId ?? '',
          district: primaryDistrict?.name ?? primaryDistrictId,
          districtId: primaryDistrictId.isEmpty ? null : primaryDistrictId,
          districtIds: _districtIds,
          description: _descCtrl.text,
          startTime: _startTime,
          endTime: _endTime,
          isActive: _isActive,
        ),
      );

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
      if (e is PostgrestException && e.code == '42501') {
        final uid = ref.read(supabaseClientProvider).auth.currentUser?.id;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Permission denied creating election.\n'
              'This usually means this account is not admin in profiles.\n'
              '${uid == null ? '' : '\nID: $uid'}',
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
    final state = _stateId == null ? null : IndiaRegionsService.getStateById(_stateId!);
    final districts = state?.districts ?? const [];
    final accent = const Color(0xFF00F2FF);

    if (roleAsync.isLoading && role == null) {
      return const Scaffold(backgroundColor: Color(0xFF020617), body: Center(child: CircularProgressIndicator()));
    }

    if (role != UserRole.admin) {
      return const Scaffold(backgroundColor: Color(0xFF020617), body: Center(child: Text('Unauthorized', style: TextStyle(color: Colors.white))));
    }

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        title: const Text('CREATE ELECTION', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14, color: Colors.white)),
        backgroundColor: const Color(0xFF020617),
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20), onPressed: () => context.pop()),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            physics: const BouncingScrollPhysics(),
            children: [
              _buildSectionHeader('BASIC CONFIGURATION'),
              _buildSolidCard(
                child: Column(
                  children: [
                    _buildOutlinedField(controller: _nameCtrl, label: 'Election Title', hint: 'e.g. Lok Sabha 2026', icon: Icons.title_rounded),
                    const SizedBox(height: 20),
                    _buildOutlinedField(controller: _descCtrl, label: 'Description', hint: 'Enter election details...', icon: Icons.description_rounded, maxLines: 3),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              _buildSectionHeader('REGIONAL SCOPE'),
              _buildSolidCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Scope selector
                    const Text('Election Level', style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final entry in [
                          ('national', Icons.public_rounded, 'National'),
                          ('state', Icons.map_rounded, 'State'),
                          ('district', Icons.location_city_rounded, 'District'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _scope = entry.$1;
                                _districtIds.clear();
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: _scope == entry.$1
                                      ? const Color(0xFF00F2FF)
                                      : Colors.black.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _scope == entry.$1
                                        ? const Color(0xFF00F2FF)
                                        : Colors.white10,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(entry.$2,
                                        size: 18,
                                        color: _scope == entry.$1 ? Colors.black : Colors.white54),
                                    const SizedBox(height: 4),
                                    Text(entry.$3,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: _scope == entry.$1 ? Colors.black : Colors.white54,
                                        )),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Country (always shown)
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.flag_rounded, color: Colors.white38, size: 20),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Country', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              const Text('India', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // State (hidden for National)
                    if (_scope != 'national') ...[
                      const SizedBox(height: 20),
                      _buildSolidDropdown<String>(
                        value: _stateId,
                        label: 'State Jurisdiction',
                        items: states.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                        onChanged: (v) => setState(() { _stateId = v; _districtIds.clear(); }),
                      ),
                    ],

                    // Districts (only for District scope)
                    if (_scope == 'district') ...[
                      const SizedBox(height: 20),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('District Constituencies', style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: districts.map((d) {
                                final isSelected = _districtIds.contains(d.id);
                                return FilterChip(
                                  label: Text(d.name, style: TextStyle(fontSize: 12, color: isSelected ? Colors.black : Colors.white70)),
                                  selected: isSelected,
                                  selectedColor: const Color(0xFF00F2FF),
                                  backgroundColor: Colors.white.withOpacity(0.05),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.transparent)),
                                  showCheckmark: false,
                                  onSelected: (selected) {
                                    setState(() {
                                      if (selected) { _districtIds.add(d.id); }
                                      else { _districtIds.remove(d.id); }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionHeader('CANDIDATES'),
                  TextButton.icon(
                    onPressed: () => setState(() => _candidateDrafts.add(_CandidateDraft())),
                    icon: Icon(Icons.add_circle_outline_rounded, color: accent, size: 18),
                    label: Text('ADD NEW', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 12)),
                  ),
                ],
              ),
              ...List.generate(_candidateDrafts.length, (index) => _buildCandidateEntry(index)),

              const SizedBox(height: 32),
              _buildSectionHeader('ELECTION TIMELINE'),
              _buildSolidCard(
                child: Column(
                  children: [
                    _buildTimePickerTile('START TIME', _startTime, () async {
                      final p = await _pickDateTime(_startTime);
                      if (p != null) setState(() => _startTime = p);
                    }),
                    const Divider(color: Colors.white10),
                    _buildTimePickerTile('END TIME', _endTime, () async {
                      final p = await _pickDateTime(_endTime);
                      if (p != null) setState(() => _endTime = p);
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 32),
              _buildSolidCard(
                child: SwitchListTile.adaptive(
                  activeColor: accent,
                  contentPadding: EdgeInsets.zero,
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                  title: const Text('DEPLOY IMMEDIATELY', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('Visible to voters upon creation', style: TextStyle(color: Colors.white38, fontSize: 11)),
                ),
              ),

              const SizedBox(height: 40),
              SizedBox(
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Text('PUBLISH ELECTION', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(title, style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
    );
  }

  Widget _buildSolidCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: child,
    );
  }

  Widget _buildOutlinedField({required TextEditingController controller, required String label, required String hint, required IconData icon, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            prefixIcon: Icon(icon, color: Colors.white38, size: 20),
            filled: true,
            fillColor: Colors.black.withOpacity(0.2),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white10)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF00F2FF))),
          ),
        ),
      ],
    );
  }

  Widget _buildSolidDropdown<T>({required T? value, required String label, required List<DropdownMenuItem<T>> items, required ValueChanged<T?> onChanged}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        DropdownButtonFormField<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          dropdownColor: const Color(0xFF0F172A),
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.black.withOpacity(0.2),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.white10)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF00F2FF))),
          ),
        ),
      ],
    );
  }

  Widget _buildCandidateEntry(int index) {
    final candidate = _candidateDrafts[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('CANDIDATE #${index + 1}', style: const TextStyle(color: Color(0xFF00F2FF), fontSize: 10, fontWeight: FontWeight.w900)),
              if (_candidateDrafts.length > 1)
                IconButton(
                  onPressed: () => setState(() => _candidateDrafts.removeAt(index).dispose()),
                  icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.redAccent, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildOutlinedField(controller: candidate.nameCtrl, label: 'Full Name', hint: 'Candidate Legal Name', icon: Icons.person_rounded),
          const SizedBox(height: 16),
          _buildOutlinedField(controller: candidate.partyCtrl, label: 'Party Affiliation', hint: 'Optional Party Name', icon: Icons.flag_rounded),
        ],
      ),
    );
  }

  Widget _buildTimePickerTile(String label, DateTime value, VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      title: Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.w900)),
      subtitle: Text(_fmtDate(value), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
      trailing: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
        child: const Icon(Icons.calendar_month_rounded, color: Color(0xFF00F2FF), size: 20),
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
