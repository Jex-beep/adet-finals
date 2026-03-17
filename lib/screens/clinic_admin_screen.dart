import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class ClinicAdminScreen extends StatefulWidget {
  const ClinicAdminScreen({super.key});

  @override
  State<ClinicAdminScreen> createState() => _ClinicAdminScreenState();
}

class _ClinicAdminScreenState extends State<ClinicAdminScreen> {
  final ApiService _api = ApiService();

  List<dynamic> _tickets = [];
  bool _isLoading = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadData(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final data = await _api.getClinicQueue();
      if (!mounted) return;
      setState(() {
        _tickets = data;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  Future<void> _callNext() async {
    try {
      await _api.callNext();
      await _loadData();
      _snack("Next person called!", Colors.green);
    } catch (e) {
      _snack("Error: $e", Colors.red);
    }
  }

  Future<void> _skip(String ticketId, String ticketNumber) async {
    final confirmed = await _confirm(
      title: "Skip Ticket #$ticketNumber?",
      body: "This person will be moved to the back of the line.",
      confirmLabel: "SKIP",
    );
    if (!confirmed) return;
    try {
      await _api.skipTicket(ticketId);
      await _loadData();
      _snack("Ticket #$ticketNumber moved to back", Colors.orange);
    } catch (e) {
      _snack("Error: $e", Colors.red);
    }
  }

  Future<void> _remove(String ticketId, String ticketNumber) async {
    final confirmed = await _confirm(
      title: "Remove Ticket #$ticketNumber?",
      body: "This will permanently remove this person from the queue.",
      confirmLabel: "REMOVE",
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _api.cancelQueue(ticketId);
      await _loadData();
      _snack("Ticket #$ticketNumber removed", Colors.red);
    } catch (e) {
      _snack("Error: $e", Colors.red);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  "CANCEL",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  confirmLabel,
                  style: TextStyle(
                    color: destructive ? const Color(0xFF701C1C) : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final waiting = _tickets.where((t) => t['status'] == 'waiting').length;
    final serving = _tickets.where((t) => t['status'] == 'serving').length;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF701C1C),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Clinic — Staff View",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF701C1C)),
            )
          : Column(
              children: [
                // ── Stats bar ─────────────────────────────────────────────
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statChip("Waiting", waiting.toString(), Colors.orange),
                      _statChip("Serving", serving.toString(), Colors.green),
                      _statChip(
                        "Total",
                        _tickets.length.toString(),
                        const Color(0xFF701C1C),
                      ),
                    ],
                  ),
                ),

                // ── Call Next button ──────────────────────────────────────
                if (waiting > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _callNext,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF701C1C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.skip_next, color: Colors.white),
                        label: const Text(
                          "CALL NEXT",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 12),

                // ── Ticket list ───────────────────────────────────────────
                Expanded(
                  child: _tickets.isEmpty
                      ? _buildEmpty()
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: _tickets.length,
                          itemBuilder: (_, i) => _buildCard(_tickets[i], i),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildCard(Map<String, dynamic> ticket, int index) {
    final id = ticket['_id'] as String? ?? '';
    final ticketNumber = ticket['ticketNumber'] as String? ?? '---';
    final name = ticket['name'] as String? ?? 'Unknown';
    final purpose = ticket['purpose'] as String? ?? '';
    final status = ticket['status'] as String? ?? 'waiting';
    final isServing = status == 'serving';

    String waitTime = '';
    if (ticket['createdAt'] != null) {
      final created = DateTime.tryParse(ticket['createdAt']);
      if (created != null) {
        final diff = DateTime.now().difference(created);
        waitTime = diff.inMinutes < 1
            ? 'Just joined'
            : '${diff.inMinutes}m waiting';
      }
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isServing ? Colors.green : Colors.transparent,
          width: isServing ? 2 : 0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top row ──────────────────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isServing ? Colors.green : const Color(0xFF701C1C),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    isServing ? '★' : '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  "#$ticketNumber",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isServing ? Colors.green : const Color(0xFF701C1C),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isServing
                        ? Colors.green.withOpacity(0.1)
                        : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isServing ? Icons.person : Icons.hourglass_top,
                        size: 12,
                        color: isServing ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isServing ? "Now Serving" : "Waiting",
                        style: TextStyle(
                          color: isServing ? Colors.green : Colors.orange,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // ── Name ─────────────────────────────────────────────────────
            Text(
              name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            // ── Purpose ──────────────────────────────────────────────────
            if (purpose.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 13,
                      color: Colors.black38,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      purpose,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),

            // ── Wait time ─────────────────────────────────────────────────
            if (waitTime.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 13,
                      color: Colors.black38,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      waitTime,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black38,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 12),

            // ── Action buttons ────────────────────────────────────────────
            Row(
              children: [
                // Skip — waiting tickets only
                if (!isServing) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _skip(id, ticketNumber),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.orange),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      icon: const Icon(
                        Icons.redo,
                        size: 15,
                        color: Colors.orange,
                      ),
                      label: const Text(
                        "Skip",
                        style: TextStyle(color: Colors.orange, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // Remove — all tickets
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _remove(id, ticketNumber),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF701C1C)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 15,
                      color: Color(0xFF701C1C),
                    ),
                    label: const Text(
                      "Remove",
                      style: TextStyle(color: Color(0xFF701C1C), fontSize: 13),
                    ),
                  ),
                ),

                // Next — serving ticket only
                if (isServing) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _callNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      icon: const Icon(
                        Icons.skip_next,
                        size: 15,
                        color: Colors.white,
                      ),
                      label: const Text(
                        "Next",
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) => Column(
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
    ],
  );

  Widget _buildEmpty() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.inbox_outlined,
          size: 64,
          color: Colors.black.withOpacity(0.2),
        ),
        const SizedBox(height: 16),
        const Text(
          "No one in queue",
          style: TextStyle(color: Colors.black45, fontSize: 16),
        ),
      ],
    ),
  );
}
