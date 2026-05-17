import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui';

import '../../../core/auth/user_role_providers.dart';
import '../services/vote_service.dart';

class VoteConfirmPage extends ConsumerStatefulWidget {
  const VoteConfirmPage({
    super.key,
    required this.electionId,
    required this.candidateId,
  });

  final String electionId;
  final String candidateId;

  @override
  ConsumerState<VoteConfirmPage> createState() => _VoteConfirmPageState();
}

class _VoteConfirmPageState extends ConsumerState<VoteConfirmPage> {
  bool _busy = false;

  String _friendlyError(Object e) {
    if (e is StateError) return e.message;
    return e.toString();
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label COPIED TO CLIPBOARD', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1)),
        backgroundColor: const Color(0xFF00F2FF).withOpacity(0.9),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _castVote(String candidateName) async {
    final accent = const Color(0xFF00F2FF);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withOpacity(0.9),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.help_outline_rounded, color: Color(0xFF00F2FF), size: 48),
                  const SizedBox(height: 24),
                  const Text('CONFIRM VOTE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 2)),
                  const SizedBox(height: 16),
                  Text(
                    'Are you sure you want to cast your immutable vote for "$candidateName"? This action cannot be reversed.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('CANCEL', style: TextStyle(color: Colors.white38, fontWeight: FontWeight.w900, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('CONFIRM', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final result = await ref.read(voteServiceProvider).castVote(
            electionId: widget.electionId,
            candidateId: widget.candidateId,
          );

      if (!mounted) return;

      final parts = result.split('|');
      final receiptId = parts[0];
      final secret = parts.length > 1 ? parts[1] : null;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: const Color(0xFF020617).withOpacity(0.95),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: const Color(0xFF00F2FF).withOpacity(0.2)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: const Color(0xFF00F2FF).withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(Icons.verified_rounded, color: Color(0xFF00F2FF), size: 40),
                    ),
                    const SizedBox(height: 24),
                    const Text('VOTE SECURED', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 2)),
                    const SizedBox(height: 8),
                    const Text('YOUR RECEIPT HAS BEEN GENERATED', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w800)),
                    
                    const SizedBox(height: 32),
                    _buildCopyableField('RECEIPT ID', receiptId),
                    if (secret != null) ...[
                      const SizedBox(height: 20),
                      _buildCopyableField('VOTER SECRET', secret, isLarge: true),
                    ],
                    
                    const SizedBox(height: 24),
                    const Text(
                      'IMPORTANT: Save these credentials. They are the only way to verify your vote in the blockchain ledger.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.w700, height: 1.4),
                    ),
                    
                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.05),
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.pop(context);
                        },
                        child: const Text('DISMISS & RETURN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildCopyableField(String label, String value, {bool isLarge = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    color: isLarge ? const Color(0xFF00F2FF) : Colors.white,
                    fontSize: isLarge ? 24 : 12,
                    fontWeight: isLarge ? FontWeight.w900 : FontWeight.w600,
                    letterSpacing: isLarge ? 4 : 0.5,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, color: Color(0xFF00F2FF), size: 20),
                onPressed: () => _copy(value, label),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;
    final accent = const Color(0xFF00F2FF);

    if (roleAsync.isLoading && role == null) {
      return const Scaffold(backgroundColor: Color(0xFF020617), body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        title: const Text('CONFIRM VOTE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14, color: Colors.white)),
        backgroundColor: const Color(0xFF020617),
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              const Text('YOU ARE VOTING FOR', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2)),
              const SizedBox(height: 32),
              
              // Candidate Identity Card
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent.withOpacity(0.1)),
                  boxShadow: [BoxShadow(color: accent.withOpacity(0.05), blurRadius: 20, spreadRadius: 0)],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: accent.withOpacity(0.1), shape: BoxShape.circle),
                      child: Icon(Icons.person_rounded, color: accent, size: 48),
                    ),
                    const SizedBox(height: 24),
                    Text(widget.candidateId.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1)),
                    const SizedBox(height: 8),
                    Text('CANDIDATE ID: ${widget.candidateId}', style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              
              const Spacer(),
              
              const Text(
                'This vote will be cryptographically hashed and recorded on the blockchain ledger. Once submitted, it cannot be changed or deleted.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white24, fontSize: 12, height: 1.5, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),
              
              SizedBox(
                height: 64,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 8,
                    shadowColor: accent.withOpacity(0.5),
                  ),
                  onPressed: _busy ? null : () => _castVote(widget.candidateId),
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.black)
                      : const Text('CAST MY VOTE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
