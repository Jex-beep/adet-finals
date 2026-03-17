import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'clinic_screen.dart';
import 'clinic_admin_screen.dart';
import 'admissions_screen.dart';
import 'admissions_admin_screen.dart';
import 'registrar_screen.dart';
import 'registrar_admin_screen.dart';
import 'finance_screen.dart';
import 'finance_admin_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  late Animation<double> _headerFade;
  late Animation<Offset> _headerSlide;

  final List<Animation<double>> _cardFades = [];
  final List<Animation<Offset>> _cardSlides = [];

  late Animation<double> _barFade;
  late Animation<Offset> _barSlide;

  static const double _barVisibleHeight = 77.0;

  final ApiService _api = ApiService();
  List<_ActiveQueue> _activeQueues = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _headerFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );
    _headerSlide = Tween<Offset>(begin: const Offset(0, -0.3), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.0, 0.4, curve: Curves.easeOutCubic),
          ),
        );

    const cardStarts = [0.20, 0.30, 0.40, 0.50];
    const cardEnds = [0.55, 0.65, 0.75, 0.85];
    for (int i = 0; i < 4; i++) {
      _cardFades.add(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(cardStarts[i], cardEnds[i], curve: Curves.easeOut),
        ),
      );
      _cardSlides.add(
        Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: Interval(
              cardStarts[i],
              cardEnds[i],
              curve: Curves.easeOutCubic,
            ),
          ),
        ),
      );
    }

    _barFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
    );
    _barSlide = Tween<Offset>(begin: const Offset(0, 1.0), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.65, 1.0, curve: Curves.easeOutCubic),
          ),
        );

    _controller.forward();

    _pollActiveQueues();
    // Poll every 4 seconds — same interval as office screens
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _pollActiveQueues(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _pollTimer?.cancel();
    super.dispose();
  }

  // ── Poll API for live status of each active ticket ───────────────────────

  Future<void> _pollActiveQueues() async {
    final prefs = await SharedPreferences.getInstance();

    // Map of office prefix → ticket status fetcher
    final offices = [
      _OfficeConfig(
        name: 'Clinic',
        prefix: 'clinic',
        color: const Color(0xFF701C1C),
        icon: Icons.local_hospital,
        screen: const ClinicScreen(),
        statusFetcher: (id) => _api.getTicketStatus(id),
      ),
      _OfficeConfig(
        name: 'Admissions',
        prefix: 'admissions',
        color: const Color(0xFF1565C0),
        icon: Icons.school,
        screen: const AdmissionsScreen(),
        statusFetcher: (id) => _api.getAdmissionsTicketStatus(id),
      ),
      _OfficeConfig(
        name: 'Registrar',
        prefix: 'registrar',
        color: const Color(0xFF2E7D32),
        icon: Icons.menu_book,
        screen: const RegistrarScreen(),
        statusFetcher: (id) => _api.getRegistrarTicketStatus(id),
      ),
      _OfficeConfig(
        name: 'Finance',
        prefix: 'finance',
        color: const Color(0xFF6A1B9A),
        icon: Icons.account_balance,
        screen: const FinanceScreen(),
        statusFetcher: (id) => _api.getFinanceTicketStatus(id),
      ),
    ];

    final queues = <_ActiveQueue>[];

    for (final office in offices) {
      final has = prefs.getBool('${office.prefix}_hasTicket') ?? false;
      if (!has) continue;

      final ticketId = prefs.getString('${office.prefix}_ticketId') ?? '';
      final num = prefs.getString('${office.prefix}_ticketNum') ?? '---';

      // Fetch live status from API
      String status = prefs.getString('${office.prefix}_status') ?? 'waiting';
      try {
        final liveStatus = await office.statusFetcher(ticketId);
        if (liveStatus == null) {
          // Ticket no longer exists — clear it from prefs
          await prefs.remove('${office.prefix}_hasTicket');
          await prefs.remove('${office.prefix}_ticketId');
          await prefs.remove('${office.prefix}_ticketNum');
          await prefs.remove('${office.prefix}_waiting');
          await prefs.remove('${office.prefix}_status');
          continue; // don't add to list
        }
        status = liveStatus;
        // Keep prefs in sync
        await prefs.setString('${office.prefix}_status', liveStatus);
      } catch (_) {
        // Network error — use cached status
      }

      queues.add(
        _ActiveQueue(office: office, ticketNumber: num, status: status),
      );
    }

    if (!mounted) return;
    setState(() => _activeQueues = queues);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cardData = [
      ("Finance Office", "assets/menu/finance.png"),
      ("Registrar", "assets/menu/registrar.png"),
      ("Admissions", "assets/menu/admissions.png"),
      ("Clinic", "assets/menu/clinic.png"),
    ];

    final bottomInset = MediaQuery.of(context).padding.bottom;
    final activeHeight = _activeQueues.isNotEmpty ? 110.0 : 0.0;
    final gridBottomPad = _barVisibleHeight + bottomInset + 16 + activeHeight;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 10, top: 10),
                  child: TextButton.icon(
                    onPressed: () =>
                        Navigator.pushReplacementNamed(context, '/onboarding'),
                    icon: const Icon(
                      Icons.arrow_back_ios,
                      size: 16,
                      color: Colors.black26,
                    ),
                    label: const Text(
                      "Back",
                      style: TextStyle(
                        color: Colors.black26,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                FadeTransition(
                  opacity: _headerFade,
                  child: SlideTransition(
                    position: _headerSlide,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 30,
                        vertical: 20,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "What Brings you",
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1A1A1A),
                              letterSpacing: -1,
                            ),
                          ),
                          Text(
                            "to Campass?",
                            style: TextStyle(
                              fontSize: 32,
                              color: Colors.black54,
                              height: 0.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: GridView.count(
                    padding: EdgeInsets.fromLTRB(30, 0, 30, gridBottomPad),
                    crossAxisCount: 2,
                    crossAxisSpacing: 20,
                    mainAxisSpacing: 20,
                    children: List.generate(cardData.length, (i) {
                      return FadeTransition(
                        opacity: _cardFades[i],
                        child: SlideTransition(
                          position: _cardSlides[i],
                          child: _AnimatedMenuCard(
                            title: cardData[i].$1,
                            imagePath: cardData[i].$2,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),

            // ── Active queues bar ──────────────────────────────────────────
            if (_activeQueues.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: _barVisibleHeight + bottomInset,
                child: _ActiveQueuesBar(
                  queues: _activeQueues,
                  onTap: (queue) async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => queue.office.screen),
                    );
                    _pollActiveQueues();
                  },
                ),
              ),

            // ── Bottom handle ──────────────────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FadeTransition(
                opacity: _barFade,
                child: SlideTransition(
                  position: _barSlide,
                  child: _BottomHandle(bottomInset: bottomInset),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Active queues bar ─────────────────────────────────────────────────────────

class _ActiveQueuesBar extends StatelessWidget {
  final List<_ActiveQueue> queues;
  final void Function(_ActiveQueue) onTap;

  const _ActiveQueuesBar({required this.queues, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Your Active Queues",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.black45,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: queues
                  .map((q) => _QueueChip(queue: q, onTap: onTap))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueChip extends StatelessWidget {
  final _ActiveQueue queue;
  final void Function(_ActiveQueue) onTap;

  const _QueueChip({required this.queue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isServing = queue.status == 'serving';
    final color = isServing ? Colors.green.shade700 : queue.office.color;

    return GestureDetector(
      onTap: () => onTap(queue),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isServing ? Icons.notifications_active : queue.office.icon,
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  queue.office.name,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 11,
                  ),
                ),
                Text(
                  isServing
                      ? "It's your turn!"
                      : "Ticket #${queue.ticketNumber}",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.arrow_forward_ios,
              color: Colors.white70,
              size: 11,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Data models ───────────────────────────────────────────────────────────────

class _OfficeConfig {
  final String name;
  final String prefix;
  final Color color;
  final IconData icon;
  final Widget screen;
  final Future<String?> Function(String ticketId) statusFetcher;

  const _OfficeConfig({
    required this.name,
    required this.prefix,
    required this.color,
    required this.icon,
    required this.screen,
    required this.statusFetcher,
  });
}

class _ActiveQueue {
  final _OfficeConfig office;
  final String ticketNumber;
  final String status;

  const _ActiveQueue({
    required this.office,
    required this.ticketNumber,
    required this.status,
  });
}

// ── Bottom handle ─────────────────────────────────────────────────────────────

class _BottomHandle extends StatelessWidget {
  final double bottomInset;
  const _BottomHandle({required this.bottomInset});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: const Color(0xFFDDDDDD),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 56 + bottomInset,
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Color(0xFF701C1C),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(30),
                topRight: Radius.circular(30),
              ),
            ),
            padding: EdgeInsets.only(bottom: bottomInset),
          ),
        ],
      ),
    );
  }
}

// ── Animated menu card ────────────────────────────────────────────────────────

class _AnimatedMenuCard extends StatefulWidget {
  final String title;
  final String imagePath;
  const _AnimatedMenuCard({required this.title, required this.imagePath});

  @override
  State<_AnimatedMenuCard> createState() => _AnimatedMenuCardState();
}

class _AnimatedMenuCardState extends State<_AnimatedMenuCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pressController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      reverseDuration: const Duration(milliseconds: 300),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.93).animate(
      CurvedAnimation(
        parent: _pressController,
        curve: Curves.easeIn,
        reverseCurve: Curves.elasticOut,
      ),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) => _pressController.forward();
  void _onTapUp(TapUpDetails _) => _pressController.reverse();
  void _onTapCancel() => _pressController.reverse();

  void _showAdminPin(BuildContext context, Widget adminScreen) {
    final pinController = TextEditingController();
    bool wrongPin = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: const [
              Icon(Icons.lock, color: Color(0xFF701C1C), size: 20),
              SizedBox(width: 8),
              Text(
                "Staff Access",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: TextField(
            controller: pinController,
            obscureText: true,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: InputDecoration(
              hintText: "Enter PIN",
              counterText: "",
              errorText: wrongPin ? "Incorrect PIN" : null,
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF701C1C), width: 2),
              ),
            ),
            onSubmitted: (_) {
              if (pinController.text == '2026') {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => adminScreen),
                );
              } else {
                setDialogState(() => wrongPin = true);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("CANCEL", style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () {
                if (pinController.text == '2026') {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => adminScreen),
                  );
                } else {
                  setDialogState(() => wrongPin = true);
                }
              },
              child: const Text(
                "VERIFY",
                style: TextStyle(
                  color: Color(0xFF701C1C),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _getScreen() {
    switch (widget.title) {
      case "Clinic":
        return const ClinicScreen();
      case "Admissions":
        return const AdmissionsScreen();
      case "Registrar":
        return const RegistrarScreen();
      case "Finance Office":
        return const FinanceScreen();
      default:
        return null;
    }
  }

  Widget? _getAdminScreen() {
    switch (widget.title) {
      case "Clinic":
        return const ClinicAdminScreen();
      case "Admissions":
        return const AdmissionsAdminScreen();
      case "Registrar":
        return const RegistrarAdminScreen();
      case "Finance Office":
        return const FinanceAdminScreen();
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: () {
        final screen = _getScreen();
        if (screen != null) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
        }
      },
      onLongPress: () {
        final adminScreen = _getAdminScreen();
        if (adminScreen != null) {
          _pressController.reverse();
          _showAdminPin(context, adminScreen);
        }
      },
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFF8243),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF8243).withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(widget.imagePath, height: 75, fit: BoxFit.contain),
              const SizedBox(height: 12),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
