import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _sentYourTurn = false;
  bool _sentOneMinWarning = false;
  bool _sentTwoPeople = false;
  bool _sentOnePerson = false;

  Future<void> init() async {
    const AndroidInitializationSettings android = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const InitializationSettings settings = InitializationSettings(
      android: android,
    );

    await _plugin.initialize(settings: settings);

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails android = AndroidNotificationDetails(
      'campass_queue',
      'Queue Notifications',
      channelDescription: 'Notifications for your queue status',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: android),
    );
  }

  Future<void> evaluate({
    required String status,
    required int peopleInWaiting,
    required int? secondsRemaining,
    required String ticketNumber,
  }) async {
    // 1. It's your turn
    if (status == 'serving' && !_sentYourTurn) {
      _sentYourTurn = true;
      await _show(
        id: 1,
        title: "🔔 It's your turn!",
        body: "Ticket #$ticketNumber — Please proceed to the counter now.",
      );
    }

    // 2. 1-minute warning
    if (status == 'serving' &&
        secondsRemaining != null &&
        secondsRemaining <= 60 &&
        secondsRemaining > 0 &&
        !_sentOneMinWarning) {
      _sentOneMinWarning = true;
      await _show(
        id: 2,
        title: "⚠️ 1 minute remaining!",
        body: "Ticket #$ticketNumber — Hurry! About 1 minute left.",
      );
    }

    // 3. 2 people left
    if (status == 'waiting' && peopleInWaiting == 2 && !_sentTwoPeople) {
      _sentTwoPeople = true;
      await _show(
        id: 3,
        title: "👀 Almost your turn!",
        body: "Ticket #$ticketNumber — 2 people left before you. Get ready!",
      );
    }

    // 4. 1 person left
    if (status == 'waiting' && peopleInWaiting == 1 && !_sentOnePerson) {
      _sentOnePerson = true;
      await _show(
        id: 4,
        title: "🚶 You're next!",
        body: "Ticket #$ticketNumber — Only 1 person ahead. Please be ready!",
      );
    }
  }

  void reset() {
    _sentYourTurn = false;
    _sentOneMinWarning = false;
    _sentTwoPeople = false;
    _sentOnePerson = false;
  }
}
