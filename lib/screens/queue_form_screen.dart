import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'queue_info_screen.dart';

class QueueFormScreen extends StatefulWidget {
  final String destination;
  const QueueFormScreen({super.key, required this.destination});

  @override
  State<QueueFormScreen> createState() => _QueueFormScreenState();
}

class _QueueFormScreenState extends State<QueueFormScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _purposeController = TextEditingController();
  final ApiService _apiService = ApiService();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  // ── Route join call to the correct office ────────────────────────────────
  Future<Map<String, dynamic>> _joinCorrectQueue(String name, String purpose) {
    switch (widget.destination) {
      case 'Admissions':
        return _apiService.joinAdmissionsQueue(name, purpose);
      case 'Registrar':
        return _apiService.joinRegistrarQueue(name, purpose);
      case 'Finance':
        return _apiService.joinFinanceQueue(name, purpose);
      default:
        return _apiService.joinQueue(name, purpose); // Clinic
    }
  }

  Future<void> _submitQueue() async {
    final name = _nameController.text.trim();
    final purpose = _purposeController.text.trim();

    if (name.isEmpty || purpose.isEmpty) {
      _showSnack("Please fill in all fields.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _joinCorrectQueue(name, purpose);
      if (!mounted) return;

      final mongoId = response['_id']?.toString() ?? '';
      final ticketNum = response['ticketNumber']?.toString() ?? '000';
      final currentStatus = response['status'] ?? 'waiting';

      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => QueueInfoScreen(
            ticketId: mongoId,
            ticketNumber: ticketNum,
            peopleInWaiting: 0,
            status: currentStatus,
            office: widget.destination, // ← pass correct office
          ),
        ),
      );

      if (!mounted) return;

      if (result != null && result['cancelled'] == true) {
        Navigator.pop(context, {'cancelled': true});
      } else {
        Navigator.pop(context, {
          'id': mongoId,
          'number': ticketNum,
          'waiting': result?['waiting'] ?? 0,
          'status': result?['status'] ?? currentStatus,
        });
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack("Connection Error: ${e.toString()}");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ── HAU logo watermark ─────────────────────────────────────────
          Center(
            child: Opacity(
              opacity: 0.3,
              child: Image.asset(
                'assets/haulogo.png',
                width: 500,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),

          // ── Form content ───────────────────────────────────────────────
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      color: Colors.black54,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "Before you\nproceed...",
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 50),

                  _buildLabel("Full Name"),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDecoration("Enter your name..."),
                  ),
                  const SizedBox(height: 30),

                  _buildLabel("Purpose of Visit"),
                  TextField(
                    controller: _purposeController,
                    decoration: _inputDecoration(
                      "e.g. Check-up, Consultation...",
                    ),
                  ),
                  const SizedBox(height: 50),

                  Row(
                    children: [
                      Expanded(
                        child: _buildActionButton(
                          label: "CANCEL",
                          color: const Color(0xFF701C1C),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: _buildActionButton(
                          label: "QUEUE",
                          color: const Color(0xFFFF8243),
                          onPressed: _submitQueue,
                          isPrimary: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) =>
      Text(text, style: const TextStyle(fontWeight: FontWeight.w500));

  InputDecoration _inputDecoration(String hint) => InputDecoration(
    hintText: hint,
    focusedBorder: const UnderlineInputBorder(
      borderSide: BorderSide(color: Color(0xFFFF8243), width: 2),
    ),
  );

  Widget _buildActionButton({
    required String label,
    required Color color,
    required VoidCallback onPressed,
    bool isPrimary = false,
  }) {
    return SizedBox(
      height: 55,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isLoading && isPrimary
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF701C1C),
      ),
    );
  }
}
