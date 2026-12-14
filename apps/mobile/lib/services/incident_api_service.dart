import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import '../models/incident_models.dart';

class IncidentApiService {
  final String baseUrl;
  IncidentApiService({this.baseUrl = AppConfig.apiBaseUrl});

  Future<CreatedIncident> createIncident({
    required String userId,
    required String incidentType,
    required double lat,
    required double lng,
    String triggerChannel = 'APP_DATA',
    String? callMode,
    double? accuracyMeters,
    int? batteryPercent,
  }) async {
    final payload = <String, dynamic>{
      'userId': userId,
      'incidentType': incidentType,
      'triggerChannel': triggerChannel,
      'lat': lat,
      'lng': lng,
      'capturedAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (callMode != null) payload['callMode'] = callMode;
    if (accuracyMeters != null) payload['accuracyMeters'] = accuracyMeters;
    if (batteryPercent != null) payload['batteryPercent'] = batteryPercent;

    final res = await http.post(
      Uri.parse('$baseUrl/api/v1/incidents'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return CreatedIncident.fromJson(body);
    }

    throw ApiException(
      res.statusCode,
      (body['error'] as String?) ?? 'REQUEST_FAILED',
      (body['message'] as String?) ?? 'Unable to process request',
    );
  }

  Future<void> markFalseAlarm({
    required String incidentId,
    String actorRole = 'USER',
    String? nationalIdLast4,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'actorRole': actorRole,
    };
    if (nationalIdLast4 != null && nationalIdLast4.isNotEmpty) {
      payload['nationalIdLast4'] = nationalIdLast4;
    }
    if (notes != null && notes.isNotEmpty) {
      payload['notes'] = notes;
    }

    final res = await http.post(
      Uri.parse('$baseUrl/api/v1/incidents/$incidentId/false-alarm'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return;
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    throw ApiException(
      res.statusCode,
      (body['error'] as String?) ?? 'FALSE_ALARM_FAILED',
      (body['message'] as String?) ?? 'Could not cancel alert',
    );
  }
}