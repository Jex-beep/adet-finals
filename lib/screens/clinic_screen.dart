import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'queue_form_screen.dart';
import 'queue_info_screen.dart';

class ClinicScreen extends StatefulWidget {
  const ClinicScreen({super.key});

  @override
  State<ClinicScreen> createState() => _ClinicScreenState();
}

class _ClinicScreenState extends State<ClinicScreen> {
  final ApiService _apiService = ApiService();
  bool _isAdmin = false;

  Map<String, dynamic>? _clinicData;
  bool _isLoadingClinic = true;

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
    _loadClinicData();
    _loadTicket();
    _statsTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadClinicData(),
    );
  }

  @override
  void dispose() {
    _floatingCardTimer?.cancel();
    _statsTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadClinicData() async {
    try {
      final data = await _apiService.getClinicData();
      if (!mounted) return;
      setState(() {
        _clinicData = data;
        _isLoadingClinic = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingClinic = false);
    }
  }

  // ── Ticket persistence — uses clinic_ prefix so other offices are safe ────

  Future<void> _loadTicket() async {
    final prefs = await SharedPreferences.getInstance();
    final has = prefs.getBool('clinic_hasTicket') ?? false;
    final id = prefs.getString('clinic_ticketId') ?? "";
    final num = prefs.getString('clinic_ticketNum') ?? "";
    final waiting = prefs.getInt('clinic_waiting') ?? 0;
    final status = prefs.getString('clinic_status') ?? "waiting";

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
    await prefs.setBool('clinic_hasTicket', true);
    await prefs.setString('clinic_ticketId', data['id'] ?? data['_id'] ?? "");
    await prefs.setString(
      'clinic_ticketNum',
      data['number'] ?? data['ticketNumber'] ?? "",
    );
    await prefs.setInt('clinic_waiting', data['waiting'] ?? 0);
    await prefs.setString('clinic_status', data['status'] ?? "waiting");
    await _loadTicket();
  }

  Future<void> _clearTicket() async {
    _floatingCardTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    // ← Remove only clinic keys, never prefs.clear()
    await prefs.remove('clinic_hasTicket');
    await prefs.remove('clinic_ticketId');
    await prefs.remove('clinic_ticketNum');
    await prefs.remove('clinic_waiting');
    await prefs.remove('clinic_status');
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
        final ticketStatus = await _apiService.getTicketStatus(activeTicketId);
        if (!mounted) return;
        if (ticketStatus == null) {
          await _clearTicket();
          await _loadClinicData();
          return;
        }
        setState(() => activeStatus = ticketStatus);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('clinic_status', ticketStatus);
      } catch (_) {}
    });
  }

  void _restartStatsTimer() {
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadClinicData(),
    );
  }

  Future<void> _callNext() async {
    try {
      await _apiService.callNext();
      await _loadClinicData();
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
              } else {
                _showSnack("Wrong PIN", Colors.red);
              }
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
          office: 'Clinic',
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
      await prefs.setInt('clinic_waiting', newWaiting);
      await prefs.setString('clinic_status', newStatus);
      _startFloatingCardPolling();
    }

    await _loadClinicData();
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
        builder: (_) => const QueueFormScreen(destination: "Clinic"),
      ),
    );

    if (!mounted) return;
    if (result != null && result['cancelled'] != true)
      await _saveTicket(result);
    await _loadClinicData();
    _restartStatsTimer();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingClinic && _clinicData == null) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFFF8243)),
        ),
      );
    }
    if (_clinicData == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: _buildErrorState("Could not load clinic data"),
      );
    }

    final data = _clinicData!;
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
              'assets/Clinicpic.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: const Color(0xFF701C1C),
                child: const Center(
                  child: Icon(
                    Icons.local_hospital,
                    size: 80,
                    color: Colors.white30,
                  ),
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
                      "The Holy Angel University Clinic provides accessible and reliable healthcare services to students, faculty, and staff, ensuring timely medical assistance, health monitoring, and a safe campus environment.",
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Divider(color: Colors.black12),
                    const SizedBox(height: 20),
                    _buildDetailItem("Opening Hours:", "8:00 AM - 9:00 PM"),
                    _buildDetailItem("Location:", "PGN Hall"),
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
                          : const Color(0xFFFF8243),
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
            color: isTurn ? Colors.green.shade700 : const Color(0xFF701C1C),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                blurRadius: 12,
                color: (isTurn ? Colors.green : const Color(0xFF701C1C))
                    .withOpacity(0.35),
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
          "Clinic",
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A1A1A),
          ),
        ),
      ),
      _buildStatusBadge(data['isOpen'] ?? true),
    ],
  );

  Widget _buildStats(int queueCount, int waitTime) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: [
      _buildStatColumn(queueCount.toString(), "People In Waiting", Colors.red),
      _buildStatColumn(
        "$waitTime",
        "Approx. Wait Time",
        Colors.red,
        isTime: true,
      ),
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
          onPressed: _loadClinicData,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF8243),
          ),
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
