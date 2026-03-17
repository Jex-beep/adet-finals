import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'https://adet-finals.onrender.com/api';

  // ── CLINIC ───────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getClinicData() async {
    final response = await http.get(Uri.parse('$baseUrl/clinic'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load clinic data');
  }

  Future<Map<String, dynamic>> joinQueue(String name, String purpose) async {
    final response = await http.post(
      Uri.parse('$baseUrl/clinic/join'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name, 'purpose': purpose}),
    );
    if (response.statusCode == 201 || response.statusCode == 200)
      return json.decode(response.body);
    throw Exception(
      json.decode(response.body)['message'] ?? 'Failed to join queue',
    );
  }

  Future<Map<String, dynamic>?> getTicketInfo(String ticketId) async {
    if (ticketId.isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/clinic/ticket/$ticketId'),
      );
      if (response.statusCode == 200) return json.decode(response.body);
      if (response.statusCode == 404) return null;
    } catch (_) {}
    return null;
  }

  Future<String?> getTicketStatus(String ticketId) async {
    final info = await getTicketInfo(ticketId);
    return info?['status'] as String?;
  }

  Future<String?> getNowServingNumber() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/clinic/serving'));
      if (response.statusCode == 200)
        return json.decode(response.body)['ticketNumber'] as String?;
    } catch (_) {}
    return null;
  }

  Future<void> cancelQueue(String ticketId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/clinic/cancel/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to cancel queue',
      );
  }

  Future<List<dynamic>> callNext() async {
    final response = await http.post(Uri.parse('$baseUrl/clinic/next'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to update queue');
  }

  Future<List<dynamic>> getClinicQueue() async {
    final response = await http.get(Uri.parse('$baseUrl/clinic/queue'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load clinic queue');
  }

  Future<void> skipTicket(String ticketId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/clinic/skip/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to skip ticket',
      );
  }

  // ── ADMISSIONS ───────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getAdmissionsData() async {
    final response = await http.get(Uri.parse('$baseUrl/admissions'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load admissions data');
  }

  Future<Map<String, dynamic>> joinAdmissionsQueue(
    String name,
    String purpose,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/admissions/join'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name, 'purpose': purpose}),
    );
    if (response.statusCode == 201 || response.statusCode == 200)
      return json.decode(response.body);
    throw Exception(
      json.decode(response.body)['message'] ??
          'Failed to join admissions queue',
    );
  }

  Future<Map<String, dynamic>?> getAdmissionsTicketInfo(String ticketId) async {
    if (ticketId.isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/admissions/ticket/$ticketId'),
      );
      if (response.statusCode == 200) return json.decode(response.body);
      if (response.statusCode == 404) return null;
    } catch (_) {}
    return null;
  }

  Future<String?> getAdmissionsTicketStatus(String ticketId) async {
    final info = await getAdmissionsTicketInfo(ticketId);
    return info?['status'] as String?;
  }

  Future<String?> getAdmissionsNowServing() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/admissions/serving'));
      if (response.statusCode == 200)
        return json.decode(response.body)['ticketNumber'] as String?;
    } catch (_) {}
    return null;
  }

  Future<void> cancelAdmissionsQueue(String ticketId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/admissions/cancel/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to cancel',
      );
  }

  Future<List<dynamic>> callNextAdmissions() async {
    final response = await http.post(Uri.parse('$baseUrl/admissions/next'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to update queue');
  }

  Future<List<dynamic>> getAdmissionsQueue() async {
    final response = await http.get(Uri.parse('$baseUrl/admissions/queue'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load admissions queue');
  }

  Future<void> skipAdmissionsTicket(String ticketId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/admissions/skip/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to skip ticket',
      );
  }

  // ── REGISTRAR ────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getRegistrarData() async {
    final response = await http.get(Uri.parse('$baseUrl/registrar'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load registrar data');
  }

  Future<Map<String, dynamic>> joinRegistrarQueue(
    String name,
    String purpose,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/registrar/join'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name, 'purpose': purpose}),
    );
    if (response.statusCode == 201 || response.statusCode == 200)
      return json.decode(response.body);
    throw Exception(
      json.decode(response.body)['message'] ?? 'Failed to join registrar queue',
    );
  }

  Future<Map<String, dynamic>?> getRegistrarTicketInfo(String ticketId) async {
    if (ticketId.isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/registrar/ticket/$ticketId'),
      );
      if (response.statusCode == 200) return json.decode(response.body);
      if (response.statusCode == 404) return null;
    } catch (_) {}
    return null;
  }

  Future<String?> getRegistrarTicketStatus(String ticketId) async {
    final info = await getRegistrarTicketInfo(ticketId);
    return info?['status'] as String?;
  }

  Future<String?> getRegistrarNowServing() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/registrar/serving'));
      if (response.statusCode == 200)
        return json.decode(response.body)['ticketNumber'] as String?;
    } catch (_) {}
    return null;
  }

  Future<void> cancelRegistrarQueue(String ticketId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/registrar/cancel/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to cancel',
      );
  }

  Future<List<dynamic>> callNextRegistrar() async {
    final response = await http.post(Uri.parse('$baseUrl/registrar/next'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to update queue');
  }

  Future<List<dynamic>> getRegistrarQueue() async {
    final response = await http.get(Uri.parse('$baseUrl/registrar/queue'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load registrar queue');
  }

  Future<void> skipRegistrarTicket(String ticketId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/registrar/skip/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to skip ticket',
      );
  }

  // ── FINANCE ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getFinanceData() async {
    final response = await http.get(Uri.parse('$baseUrl/finance'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load finance data');
  }

  Future<Map<String, dynamic>> joinFinanceQueue(
    String name,
    String purpose,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/finance/join'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({'name': name, 'purpose': purpose}),
    );
    if (response.statusCode == 201 || response.statusCode == 200)
      return json.decode(response.body);
    throw Exception(
      json.decode(response.body)['message'] ?? 'Failed to join finance queue',
    );
  }

  Future<Map<String, dynamic>?> getFinanceTicketInfo(String ticketId) async {
    if (ticketId.isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/finance/ticket/$ticketId'),
      );
      if (response.statusCode == 200) return json.decode(response.body);
      if (response.statusCode == 404) return null;
    } catch (_) {}
    return null;
  }

  Future<String?> getFinanceTicketStatus(String ticketId) async {
    final info = await getFinanceTicketInfo(ticketId);
    return info?['status'] as String?;
  }

  Future<String?> getFinanceNowServing() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/finance/serving'));
      if (response.statusCode == 200)
        return json.decode(response.body)['ticketNumber'] as String?;
    } catch (_) {}
    return null;
  }

  Future<void> cancelFinanceQueue(String ticketId) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/finance/cancel/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to cancel',
      );
  }

  Future<List<dynamic>> callNextFinance() async {
    final response = await http.post(Uri.parse('$baseUrl/finance/next'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to update queue');
  }

  Future<List<dynamic>> getFinanceQueue() async {
    final response = await http.get(Uri.parse('$baseUrl/finance/queue'));
    if (response.statusCode == 200) return json.decode(response.body);
    throw Exception('Failed to load finance queue');
  }

  Future<void> skipFinanceTicket(String ticketId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/finance/skip/$ticketId'),
    );
    if (response.statusCode != 200)
      throw Exception(
        json.decode(response.body)['message'] ?? 'Failed to skip ticket',
      );
  }
}
