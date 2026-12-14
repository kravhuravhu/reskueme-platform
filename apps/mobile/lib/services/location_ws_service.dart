import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../config/app_config.dart';

class LocationWsService {
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  final StreamController _eventsController = StreamController.broadcast();
  int _seq = 1;

  Stream get events => _eventsController.stream;

  void connect({String url = AppConfig.wsUrl}) {
    _sub?.cancel();
    _channel?.sink.close();
    _seq = 1;

    final channel = WebSocketChannel.connect(Uri.parse(url));
    _channel = channel;

    _sub = channel.stream.listen(
      (dynamic raw) {
        try {
          if (raw is String) {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              _eventsController.add(Map<String, dynamic>.from(decoded));
            }
          }
        } catch (_) {
          // Ignore malformed frames
        }
      },
      onError: (Object err) {
        _eventsController.add({
          'event': 'ws.error',
          'message': err.toString(),
        });
      },
      onDone: () {
        _eventsController.add({'event': 'ws.closed'});
      },
    );
  }

  void sendPing({
    required String incidentId,
    required double lat,
    required double lng,
    double? accuracyMeters,
    double? speedMps,
    double? headingDegrees,
    int? batteryPercent,
  }) {
    final ch = _channel;
    if (ch == null) return;
    _seq += 1;

    final frame = <String, dynamic>{
      'event': 'location.ping',
      'incidentId': incidentId,
      'sequenceNum': _seq,
      'lat': lat,
      'lng': lng,
      'capturedAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (accuracyMeters != null) frame['accuracyMeters'] = accuracyMeters;
    if (speedMps != null) frame['speedMps'] = speedMps;
    if (headingDegrees != null) frame['headingDegrees'] = headingDegrees;
    if (batteryPercent != null) frame['batteryPercent'] = batteryPercent;

    ch.sink.add(jsonEncode(frame));
  }

  void dispose() {
    _sub?.cancel();
    _channel?.sink.close();
    _eventsController.close();
  }
}