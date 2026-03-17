import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'queue_form_screen.dart';
import 'queue_info_screen.dart';

class AdmissionsScreen extends StatefulWidget {
  const AdmissionsScreen({super.key});

  @override
  State<AdmissionsScreen> createState() => _AdmissionsScreenState();
}

class _AdmissionsScreenState extends State<AdmissionsScreen> {
  final ApiService _apiService = ApiService();
  bool _isAdmin = false;

  static const Color _accent = Color(0xFF1565C0);

  Map<String, dynamic>? _officeData;
  bool _isLoading = true;

  bool hasActiveTicket = false;
  String activeTicketId = "";
  String activeTicketNumber = "";
  int activeWaitingCount = 0;
  String activeStatus = "waiting";

  Timer? _floatingCardTimer;
  Timer? _statsTimer;

  @override
  void initState() {
    super.initState();
    _loadOfficeData();
    _loadTicket();
    _statsTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadOfficeData(),
    );
  }

  @override
  void dispose() {
    _floatingCardTimer?.cancel();
    _statsTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOfficeData() async {
    try {
      final data = await _apiService.getAdmissionsData();
      if (!mounted) return;
      setState(() {
        _officeData = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadTicket() async {
    final prefs = await SharedPreferences.getInstance();
    final has = prefs.getBool('admissions_hasTicket') ?? false;
    final id = prefs.getString('admissions_ticketId') ?? "";
    final num = prefs.getString('admissions_ticketNum') ?? "";
    final waiting = prefs.getInt('admissions_waiting') ?? 0;
    final status = prefs.getString('admissions_status') ?? "waiting";
    if (!mounted) return;
    setState(() {
      hasActiveTicket = has;
      activeTicketId = id;
      activeTicketNumber = num;
      activeWaitingCount = waiting;
      activeStatus = status;
    });
    if (has) _startFloatingCardPolling();
  }

  Future<void> _saveTicket(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('admissions_hasTicket', true);
    await prefs.setString(
      'admissions_ticketId',
      data['id'] ?? data['_id'] ?? "",
    );
    await prefs.setString(
      'admissions_ticketNum',
      data['number'] ?? data['ticketNumber'] ?? "",
    );
    await prefs.setInt('admissions_waiting', data['waiting'] ?? 0);
    await prefs.setString('admissions_status', data['status'] ?? "waiting");
    await _loadTicket();
  }

  Future<void> _clearTicket() async {
    _floatingCardTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('admissions_hasTicket');
    await prefs.remove('admissions_ticketId');
    await prefs.remove('admissions_ticketNum');
    await prefs.remove('admissions_waiting');
    await prefs.remove('admissions_status');
    if (!mounted) return;
    setState(() {
      hasActiveTicket = false;
      activeTicketId = "";
      activeTicketNumber = "";
      activeWaitingCount = 0;
      activeStatus = "waiting";
    });
  }

  void _startFloatingCardPolling() {
    _floatingCardTimer?.cancel();
    _floatingCardTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!hasActiveTicket || !mounted) return;
      try {
        final ticketStatus = await _apiService.getAdmissionsTicketStatus(
          activeTicketId,
        );
        if (!mounted) return;
        if (ticketStatus == null) {
          await _clearTicket();
          await _loadOfficeData();
          return;
        }
        setState(() => activeStatus = ticketStatus);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('admissions_status', ticketStatus);
      } catch (_) {}
    });
  }

  void _restartStatsTimer() {
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadOfficeData(),
    );
  }

  Future<void> _callNext() async {
    try {
      await _apiService.callNextAdmissions();
      await _loadOfficeData();
    } catch (e) {
      if (!mounted) return;
      _showSnack("Error: $e", Colors.red);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showAdminAuth() {
    final pin = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Staff Access"),
        content: TextField(
          controller: pin,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(hintText: "Enter PIN"),
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (pin.text == "2026") {
                Navigator.pop(context);
                setState(() => _isAdmin = true);
              } else
                _showSnack("Wrong PIN", Colors.red);
            },
            child: const Text("Verify"),
          ),
        ],
      ),
    );
  }

  Future<void> _openQueueInfo() async {
    _floatingCardTimer?.cancel();
    _statsTimer?.cancel();

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QueueInfoScreen(
          ticketId: activeTicketId,
          ticketNumber: activeTicketNumber,
          peopleInWaiting: activeWaitingCount,
          status: activeStatus,
          office: 'Admissions',
        ),
      ),
    );

    if (!mounted) return;
    if (result == null) {
      _startFloatingCardPolling();
      _restartStatsTimer();
      return;
    }

    if (result['cancelled'] == true) {
      await _clearTicket();
    } else {
      final newWaiting = result['waiting'] ?? activeWaitingCount;
      final newStatus = result['status'] ?? activeStatus;
      setState(() {
        activeWaitingCount = newWaiting;
        activeStatus = newStatus;
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('admissions_waiting', newWaiting);
      await prefs.setString('admissions_status', newStatus);
      _startFloatingCardPolling();
    }
    await _loadOfficeData();
    _restartStatsTimer();
  }

  Future<void> _onQueueButtonPressed() async {
    if (_isAdmin) {
      await _callNext();
      return;
    }
    if (hasActiveTicket) return;
    _statsTimer?.cancel();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const QueueFormScreen(destination: "Admissions"),
      ),
    );
    if (!mounted) return;
    if (result != null && result['cancelled'] != true)
      await _saveTicket(result);
    await _loadOfficeData();
    _restartStatsTimer();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _officeData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: _accent)),
      );
    }
    if (_officeData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: _buildErrorState("Could not load admissions data"),
      );
    }

    final data = _officeData!;
    final queueCount = data['queueCount'] ?? 0;
    final waitTime = queueCount * 4;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).size.height * 0.45,
            child: Image.asset(
              'assets/Admissionspic.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: _accent,
                child: const Center(
                  child: Icon(Icons.school, size: 80, color: Colors.white30),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: MediaQuery.of(context).size.height * 0.62,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(40),
                  topRight: Radius.circular(40),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 35,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(data),
                    const SizedBox(height: 12),
                    const Text(
                      "The Holy Angel University Admission Office assists incoming and transferee students by guiding them through application and enrollment procedures, providing clear information on requirements, and supporting a smooth admission process.",
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Divider(color: Colors.black12),
                    const SizedBox(height: 20),
                    _buildDetailItem("Opening Hours:", "8:00 AM - 5:00 PM"),
                    _buildDetailItem(
                      "Location:",
                      "Main Building, Ground Floor",
                    ),
                    _buildDetailItem("Business Days:", "Mon-Fri"),
                    const SizedBox(height: 30),
                    _buildStats(queueCount, waitTime),
                    const SizedBox(height: 40),
                    _buildButton(
                      _isAdmin
                          ? "CALL NEXT"
                          : hasActiveTicket
                          ? "ALREADY IN QUEUE"
                          : "QUEUE",
                      _isAdmin
                          ? Colors.black
                          : hasActiveTicket
                          ? Colors.grey
                          : _accent,
                      _onQueueButtonPressed,
                    ),
                    if (_isAdmin) _buildExitStaffButton(),
                    if (hasActiveTicket) const SizedBox(height: 110),
                  ],
                ),
              ),
            ),
          ),
          _buildTopBackButton(),
          if (hasActiveTicket) _buildFloatingTicketCard(),
        ],
      ),
    );
  }

  Widget _buildFloatingTicketCard() {
    final isTurn = activeStatus == 'serving';
    return Positioned(
      bottom: 20,
      left: 20,
      right: 20,
      child: GestureDetector(
        onTap: _openQueueInfo,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isTurn ? Colors.green.shade700 : _accent,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                blurRadius: 12,
                color: (isTurn ? Colors.green : _accent).withOpacity(0.35),
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                isTurn ? Icons.notifications_active : Icons.confirmation_number,
                color: Colors.white,
                size: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isTurn ? "It's your turn!" : "You are currently in line",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      isTurn
                          ? "Proceed to the counter now"
                          : "Ticket #$activeTicketNumber  •  $activeWaitingCount waiting",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                color: Colors.white,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Map<String, dynamic> data) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      GestureDetector(
        onLongPress: _showAdminAuth,
        child: const Text(
          "Admissions",
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A1A1A),
          ),
        ),
      ),
      _buildStatusBadge(data['isOpen'] ?? true),
    ],
  );

  Widget _buildStats(int q, int w) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: [
      _buildStatColumn(q.toString(), "People In Waiting", _accent),
      _buildStatColumn("$w", "Approx. Wait Time", _accent, isTime: true),
    ],
  );

  Widget _buildTopBackButton() => Positioned(
    top: 55,
    left: 20,
    child: Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black),
        onPressed: () => Navigator.pop(context),
      ),
    ),
  );

  Widget _buildExitStaffButton() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Center(
      child: TextButton(
        onPressed: () => setState(() => _isAdmin = false),
        child: const Text(
          "Exit Staff Mode",
          style: TextStyle(color: Colors.black38),
        ),
      ),
    ),
  );

  Widget _buildErrorState(String error) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.wifi_off, size: 60, color: Colors.black26),
        const SizedBox(height: 16),
        Text(
          "Connection Error\n$error",
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _loadOfficeData,
          style: ElevatedButton.styleFrom(backgroundColor: _accent),
          child: const Text("Retry", style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );

  Widget _buildDetailItem(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        Text(
          value,
          style: const TextStyle(color: Colors.black87, fontSize: 15),
        ),
      ],
    ),
  );

  Widget _buildStatColumn(
    String val,
    String label,
    Color color, {
    bool isTime = false,
  }) => Column(
    children: [
      RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: val,
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (isTime)
              TextSpan(
                text: " Min",
                style: TextStyle(fontSize: 18, color: color.withOpacity(0.6)),
              ),
          ],
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          color: Colors.black54,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );

  Widget _buildButton(String label, Color color, VoidCallback onTap) =>
      SizedBox(
        width: double.infinity,
        height: 58,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            elevation: 4,
            shadowColor: color.withOpacity(0.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),
      );

  Widget _buildStatusBadge(bool isOpen) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: isOpen ? Colors.green : Colors.red,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(
      isOpen ? "Open" : "Closed",
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
    ),
  );
}
