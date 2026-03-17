import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';

class QueueInfoScreen extends StatefulWidget {
  final String ticketId;
  final String ticketNumber;
  final int peopleInWaiting;
  final String status;
  final String office; // 'Clinic' | 'Admissions' | 'Registrar' | 'Finance'

  const QueueInfoScreen({
    super.key,
    required this.ticketId,
    required this.ticketNumber,
    required this.peopleInWaiting,
    required this.status,
    this.office = 'Clinic', // default so existing calls don't break
  });

  @override
  State<QueueInfoScreen> createState() => _QueueInfoScreenState();
}

class _QueueInfoScreenState extends State<QueueInfoScreen>
    with TickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  final NotificationService _notifService = NotificationService();

  late int _peopleInWaiting;
  late String _status;
  late String _ticketId;
  late String _ticketNumber;
  String? _nowServingNumber;
  int? _secondsRemaining;

  Timer? _pollingTimer;
  Timer? _countdownTimer;

  late AnimationController _loadController;
  late AnimationController _pulseController;
  late AnimationController _countUpController;

  late Animation<double> _cardFade;
  late Animation<Offset> _cardSlide;
  late Animation<double> _statsFade;
  late Animation<Offset> _statsSlide;
  late Animation<double> _buttonFade;
  late Animation<Offset> _buttonSlide;
  late Animation<double> _pulseAnim;

  int _displayedTicketNumber = 0;
  late int _targetTicketNumber;
  Timer? _countUpTimer;

  String _previousStatus = 'waiting';

  // ── Office-aware API calls ───────────────────────────────────────────────

  Future<Map<String, dynamic>> _getOfficeData() {
    switch (widget.office) {
      case 'Admissions':
        return _apiService.getAdmissionsData();
      case 'Registrar':
        return _apiService.getRegistrarData();
      case 'Finance':
        return _apiService.getFinanceData();
      default:
        return _apiService.getClinicData();
    }
  }

  Future<Map<String, dynamic>?> _getTicketInfo(String id) {
    switch (widget.office) {
      case 'Admissions':
        return _apiService.getAdmissionsTicketInfo(id);
      case 'Registrar':
        return _apiService.getRegistrarTicketInfo(id);
      case 'Finance':
        return _apiService.getFinanceTicketInfo(id);
      default:
        return _apiService.getTicketInfo(id);
    }
  }

  Future<String?> _getNowServing() {
    switch (widget.office) {
      case 'Admissions':
        return _apiService.getAdmissionsNowServing();
      case 'Registrar':
        return _apiService.getRegistrarNowServing();
      case 'Finance':
        return _apiService.getFinanceNowServing();
      default:
        return _apiService.getNowServingNumber();
    }
  }

  Future<void> _cancelTicket(String id) {
    switch (widget.office) {
      case 'Admissions':
        return _apiService.cancelAdmissionsQueue(id);
      case 'Registrar':
        return _apiService.cancelRegistrarQueue(id);
      case 'Finance':
        return _apiService.cancelFinanceQueue(id);
      default:
        return _apiService.cancelQueue(id);
    }
  }

  // ── Init ─────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _peopleInWaiting = widget.peopleInWaiting;
    _status = widget.status;
    _previousStatus = widget.status;
    _ticketId = widget.ticketId;
    _ticketNumber = widget.ticketNumber;
    _targetTicketNumber = int.tryParse(widget.ticketNumber) ?? 0;

    _setupAnimations();
    _startCountUp();
    _loadController.forward();
    _fetchNowServing();
    _startPolling();
  }

  void _setupAnimations() {
    _loadController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _cardFade = CurvedAnimation(
      parent: _loadController,
      curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
    );
    _cardSlide = Tween<Offset>(begin: const Offset(0, -0.2), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _loadController,
            curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
          ),
        );

    _statsFade = CurvedAnimation(
      parent: _loadController,
      curve: const Interval(0.3, 0.7, curve: Curves.easeOut),
    );
    _statsSlide = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _loadController,
            curve: const Interval(0.3, 0.7, curve: Curves.easeOutCubic),
          ),
        );

    _buttonFade = CurvedAnimation(
      parent: _loadController,
      curve: const Interval(0.6, 1.0, curve: Curves.easeOut),
    );
    _buttonSlide = Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _loadController,
            curve: const Interval(0.6, 1.0, curve: Curves.easeOutCubic),
          ),
        );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    if (_status == 'serving') _startPulse();

    _countUpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  void _startCountUp() {
    _displayedTicketNumber = 0;
    final steps = _targetTicketNumber;
    if (steps <= 0) {
      setState(() => _displayedTicketNumber = 0);
      return;
    }
    final interval = Duration(
      milliseconds: (700 / steps).clamp(20, 80).toInt(),
    );
    _countUpTimer = Timer.periodic(interval, (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _displayedTicketNumber++;
        if (_displayedTicketNumber >= _targetTicketNumber) {
          _displayedTicketNumber = _targetTicketNumber;
          t.cancel();
        }
      });
    });
  }

  void _startPulse() => _pulseController.repeat(reverse: true);
  void _stopPulse() {
    _pulseController.stop();
    _pulseController.reset();
  }

  Future<void> _fetchNowServing() async {
    try {
      final number = await _getNowServing();
      if (!mounted) return;
      setState(() => _nowServingNumber = number);
    } catch (_) {}
  }

  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      try {
        final data = await _getOfficeData();
        final ticketInfo = await _getTicketInfo(_ticketId);
        final nowServing = await _getNowServing();

        if (!mounted) return;

        if (ticketInfo == null) {
          _notifService.reset();
          _countdownTimer?.cancel();
          Navigator.pop(context, {'cancelled': true});
          return;
        }

        final newCount = data['queueCount'] ?? _peopleInWaiting;
        final newStatus = ticketInfo['status'] as String? ?? _status;
        final newRemaining = ticketInfo['secondsRemaining'] as int?;

        if (_previousStatus != newStatus) {
          if (newStatus == 'serving')
            _startPulse();
          else
            _stopPulse();
          _previousStatus = newStatus;
        }

        setState(() {
          _peopleInWaiting = newCount;
          _status = newStatus;
          _nowServingNumber = nowServing;
        });

        await _notifService.evaluate(
          status: newStatus,
          peopleInWaiting: newCount,
          secondsRemaining: newRemaining ?? _secondsRemaining,
          ticketNumber: _ticketNumber,
        );

        if (newStatus == 'serving' && newRemaining != null) {
          _syncCountdown(newRemaining);
        }
      } catch (_) {}
    });
  }

  void _syncCountdown(int serverSeconds) {
    _countdownTimer?.cancel();
    if (!mounted) return;
    setState(() => _secondsRemaining = serverSeconds);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _countdownTimer?.cancel();
        return;
      }
      setState(() {
        if (_secondsRemaining != null && _secondsRemaining! > 0) {
          _secondsRemaining = _secondsRemaining! - 1;
        }
      });
      if (_secondsRemaining != null) {
        _notifService.evaluate(
          status: _status,
          peopleInWaiting: _peopleInWaiting,
          secondsRemaining: _secondsRemaining,
          ticketNumber: _ticketNumber,
        );
      }
    });
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _countdownTimer?.cancel();
    _countUpTimer?.cancel();
    _loadController.dispose();
    _pulseController.dispose();
    _countUpController.dispose();
    super.dispose();
  }

  void _goBack() {
    _pollingTimer?.cancel();
    _countdownTimer?.cancel();
    Navigator.pop(context, {
      'id': _ticketId,
      'number': _ticketNumber,
      'waiting': _peopleInWaiting,
      'status': _status,
      'cancelled': false,
    });
  }

  Future<void> _handleFinish() async {
    try {
      _pollingTimer?.cancel();
      _countdownTimer?.cancel();
      _notifService.reset();
      await _cancelTicket(_ticketId);
      if (!mounted) return;
      Navigator.pop(context, {'cancelled': true});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: ${e.toString()}")));
    }
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text("Cancel Queue?"),
        content: const Text(
          "Are you sure you want to leave the queue? This will remove your ticket permanently.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("NO", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _handleCancel();
            },
            child: const Text(
              "YES, CANCEL",
              style: TextStyle(
                color: Color(0xFF701C1C),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleCancel() async {
    try {
      await _cancelTicket(_ticketId);
      _pollingTimer?.cancel();
      _countdownTimer?.cancel();
      _notifService.reset();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Queue cancelled successfully")),
      );
      Navigator.pop(context, {'cancelled': true});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: ${e.toString()}")));
    }
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Color _countdownColor(int seconds) {
    if (seconds <= 30) return Colors.red;
    if (seconds <= 60) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final isTurn = _status == 'serving';
    final waitMins = (_peopleInWaiting * 4).toString();
    final ticketColor = isTurn ? Colors.green : const Color(0xFFFF8243);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: const Color(0xFF701C1C),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
            onPressed: _goBack,
          ),
          title: const Text(
            "Queue",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: Stack(
          children: [
            Positioned(
              bottom: -40,
              left: -30,
              child: Opacity(
                opacity: 1,
                child: Image.asset(
                  'assets/icon1.png',
                  width: 280,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 32),

                    // ── Now Serving card ───────────────────────────────────
                    FadeTransition(
                      opacity: _cardFade,
                      child: SlideTransition(
                        position: _cardSlide,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.07),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              const Text(
                                "Now Serving",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 600),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: isTurn ? Colors.green : Colors.black54,
                                ),
                                child: Text(
                                  _nowServingNumber != null
                                      ? "Customer No. $_nowServingNumber"
                                      : "No one serving yet",
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Stats ──────────────────────────────────────────────
                    FadeTransition(
                      opacity: _statsFade,
                      child: SlideTransition(
                        position: _statsSlide,
                        child: Column(
                          children: [
                            const Text(
                              "Your Number",
                              style: TextStyle(
                                fontSize: 20,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ScaleTransition(
                              scale: _pulseAnim,
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 600),
                                style: TextStyle(
                                  fontSize: 100,
                                  fontWeight: FontWeight.bold,
                                  color: ticketColor,
                                ),
                                child: isTurn
                                    ? Text(_ticketNumber)
                                    : Text(
                                        _displayedTicketNumber
                                            .toString()
                                            .padLeft(_ticketNumber.length, '0'),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (isTurn) ...[
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 600),
                                opacity: isTurn ? 1.0 : 0.0,
                                child: const Text(
                                  "It's your turn!",
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFDD2222),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (_secondsRemaining != null) ...[
                                const Text(
                                  "Time remaining",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.black45,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 300),
                                  style: TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: _countdownColor(_secondsRemaining!),
                                  ),
                                  child: Text(
                                    _formatCountdown(_secondsRemaining!),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              RichText(
                                textAlign: TextAlign.center,
                                text: const TextSpan(
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.black54,
                                    height: 1.6,
                                  ),
                                  children: [
                                    TextSpan(
                                      text:
                                          "You may now proceed to the counter.\n",
                                    ),
                                    TextSpan(
                                      text:
                                          "After completing your transaction, press\n",
                                    ),
                                    TextSpan(
                                      text: "Finish",
                                      style: TextStyle(
                                        color: Color(0xFFDD2222),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    TextSpan(text: " to complete the process."),
                                  ],
                                ),
                              ),
                            ] else ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  _buildStat(
                                    _peopleInWaiting.toString(),
                                    "People In Waiting",
                                  ),
                                  _buildStat(
                                    "$waitMins MIN",
                                    "Approx. Wait Time",
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // ── Button ─────────────────────────────────────────────
                    FadeTransition(
                      opacity: _buttonFade,
                      child: SlideTransition(
                        position: _buttonSlide,
                        child: Column(
                          children: [
                            if (isTurn) const Divider(color: Colors.black12),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              height: 55,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 600),
                                curve: Curves.easeInOut,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF8243),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFFFF8243,
                                      ).withOpacity(0.4),
                                      blurRadius: isTurn ? 16 : 4,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: isTurn
                                      ? _handleFinish
                                      : _showCancelDialog,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    isTurn ? "FINISH" : "CANCEL QUEUE",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat(String value, String label) => Column(
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: Color(0xFFDD2222),
        ),
      ),
      Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
    ],
  );
}
