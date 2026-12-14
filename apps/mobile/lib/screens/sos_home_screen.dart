import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../models/incident_models.dart';
import '../services/incident_api_service.dart';
import '../services/location_ws_service.dart';
import '../theme/reskue_theme.dart';
import '../widgets/hold_sos_button.dart';
import '../widgets/reskue_wordmark.dart';

class SosHomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleDark;

  const SosHomeScreen({
    super.key,
    required this.isDark,
    required this.onToggleDark,
  });

  @override
  State<SosHomeScreen> createState() => _SosHomeScreenState();
}

class _SosHomeScreenState extends State<SosHomeScreen> {
  final IncidentApiService _api = IncidentApiService();
  final LocationWsService _ws = LocationWsService();

  bool _subscribed = true;
  bool _sending = false;
  bool _weakGps = false;
  CreatedIncident? _activeIncident;
  String? _incidentStatus;
  String? _statusDetail;
  double? _lastAccuracy;
  int _pingsSent = 0;

  double _lat = -26.125;
  double _lng = 28.235;

  Timer? _pingTimer;
  StreamSubscription? _wsSub;

  @override
  void initState() {
    super.initState();
    _ws.connect();
    _wsSub = _ws.events.listen(_handleWsEvent);
    _refreshCurrentPosition(silent: true);
  }

  @override
  void dispose() {
    _pingTimer?.cancel();
    _wsSub?.cancel();
    _ws.dispose();
    super.dispose();
  }

  void _handleWsEvent(dynamic rawEvent) {
    if (rawEvent is! Map) return;
    final event = Map<String, dynamic>.from(rawEvent);
    final type = event['event'] as String?;
    final eventIncidentId = event['incidentId'] as String?;
    if (_activeIncident == null || eventIncidentId != _activeIncident!.incidentId) {
      return;
    }

    if (type == 'incident.escalated') {
      if (!mounted) return;
      setState(() {
        _incidentStatus = 'ESCALATED_NO_RESPONSE';
        _statusDetail = 'No answer within response window. Escalated for priority follow-up.';
      });
    } else if (type == 'incident.updated') {
      final nextStatus = event['status'] as String?;
      if (!mounted || nextStatus == null) return;
      setState(() {
        _incidentStatus = nextStatus;
        if (nextStatus == 'DISPATCH_CONFIRMED') {
          _statusDetail = 'Operator verified alert and confirmed dispatch.';
        } else if (nextStatus == 'FALSE_ALARM' || nextStatus == 'RESOLVED') {
          _statusDetail = 'Incident closed ($nextStatus).';
          _pingTimer?.cancel();
        }
      });
    }
  }

  String get _activeUserId =>
      _subscribed ? AppConfig.subscribedB2cUserId : AppConfig.unsubscribedB2cUserId;

  Future<void> _refreshCurrentPosition({bool silent = false}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted && !silent) setState(() => _weakGps = true);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted && !silent) setState(() => _weakGps = true);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );

      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _lastAccuracy = pos.accuracy;
        _weakGps = false;
      });
    } catch (_) {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (!mounted) return;
      if (lastKnown != null) {
        setState(() {
          _lat = lastKnown.latitude;
          _lng = lastKnown.longitude;
          _lastAccuracy = lastKnown.accuracy;
          _weakGps = true;
        });
      } else if (!silent) {
        setState(() => _weakGps = true);
      }
    }
  }

  Future<void> _triggerIncident(String incidentType) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _statusDetail = null;
    });

    await _refreshCurrentPosition(silent: true);

    try {
      final created = await _api.createIncident(
        userId: _activeUserId,
        incidentType: incidentType,
        lat: _lat,
        lng: _lng,
        accuracyMeters: _lastAccuracy ?? 15,
        callMode: incidentType == 'TEST_SOS' ? 'IN_APP_VOIP' : 'DIRECT_PHONE',
      );

      if (!mounted) return;
      setState(() {
        _activeIncident = created;
        _incidentStatus = created.status;
        _pingsSent = 0;
        _statusDetail = created.matchedPartner != null
            ? 'Connected to ${created.matchedPartner!.partnerName} (${created.matchedPartner!.zoneName})'
            : 'Alert registered. Awaiting operator verification.';
      });

      _startBreadcrumbStream(created.incidentId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusDetail = '${e.code}: ${e.message}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusDetail = 'Unable to reach server: $e';
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startBreadcrumbStream(String incidentId) {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      await _refreshCurrentPosition(silent: true);
      _ws.sendPing(
        incidentId: incidentId,
        lat: _lat,
        lng: _lng,
        accuracyMeters: _lastAccuracy,
      );
      if (mounted) {
        setState(() => _pingsSent += 1);
      }
    });
  }

  Future<void> _openFalseAlarmDialog() async {
    final incident = _activeIncident;
    if (incident == null) return;

    final idLast4Controller = TextEditingController();
    final notesController = TextEditingController();
    String? dialogError;
    bool submitting = false;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Cancel alert as false alarm',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Enter the last 4 digits of your ID if required for verification.',
                    style: TextStyle(fontSize: 13, color: ReskueColors.textSecondaryLight),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: idLast4Controller,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'National ID last 4 digits (optional)',
                      border: OutlineInputBorder(),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (dialogError != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: ReskueColors.alertMaroon,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setModalState(() {
                              submitting = true;
                              dialogError = null;
                            });
                            try {
                              await _api.markFalseAlarm(
                                incidentId: incident.incidentId,
                                nationalIdLast4: idLast4Controller.text.trim(),
                                notes: notesController.text.trim(),
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } on ApiException catch (e) {
                              setModalState(() {
                                submitting = false;
                                dialogError = e.message;
                              });
                            } catch (e) {
                              setModalState(() {
                                submitting = false;
                                dialogError = 'Request failed: $e';
                              });
                            }
                          },
                    child: Text(submitting ? 'Cancelling...' : 'Confirm false alarm'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: submitting ? null : () => Navigator.of(ctx).pop(false),
                    child: const Text('Keep alert active'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      _pingTimer?.cancel();
      setState(() {
        _activeIncident = null;
        _incidentStatus = null;
        _statusDetail = 'Alert cancelled as false alarm.';
      });
    }
  }

  Future<void> _showEmergencyNumbersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return const Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'National emergency numbers',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 12),
              _EmergencyDialTile(
                label: 'South African Police Service (SAPS)',
                number: '10111',
                icon: Icons.local_police_outlined,
              ),
              _EmergencyDialTile(
                label: 'Emergency Medical Services',
                number: '10177',
                icon: Icons.medical_services_outlined,
              ),
              _EmergencyDialTile(
                label: 'Mobile Emergency (GSM)',
                number: '112',
                icon: Icons.sos_outlined,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAlertActive = _activeIncident != null &&
        _incidentStatus != 'FALSE_ALARM' &&
        _incidentStatus != 'RESOLVED';

    return Scaffold(
      appBar: AppBar(
        title: const ReskueWordmark(),
        actions: <Widget>[
          IconButton(
            tooltip: 'Emergency numbers',
            icon: const Icon(Icons.phone_in_talk_outlined),
            onPressed: _showEmergencyNumbersSheet,
          ),
          IconButton(
            tooltip: 'Toggle night mode',
            icon: Icon(
              widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            onPressed: widget.onToggleDark,
          ),
          TextButton(
            onPressed: isAlertActive
                ? null
                : () => setState(() {
                      _subscribed = !_subscribed;
                      _statusDetail = null;
                    }),
            child: Text(_subscribed ? 'Subscribed' : 'Free'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      _StatusBadge(
                        label: isAlertActive
                            ? (_incidentStatus ?? 'ACTIVE')
                            : (_subscribed ? 'Covered' : 'Free · 1 Test SOS / mo'),
                        tone: isAlertActive
                            ? _BadgeTone.alert
                            : (_subscribed ? _BadgeTone.ok : _BadgeTone.muted),
                        icon: isAlertActive
                            ? Icons.emergency_share_outlined
                            : (_subscribed
                                ? Icons.verified_user_outlined
                                : Icons.lock_outline),
                      ),
                      if (_weakGps) ...<Widget>[
                        const SizedBox(width: 8),
                        const _StatusBadge(
                          label: 'Weak GPS',
                          tone: _BadgeTone.pending,
                          icon: Icons.location_searching,
                        ),
                      ],
                    ],
                  ),
                  if (isAlertActive) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: ReskueColors.lineLight),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.gps_fixed,
                            color: ReskueColors.alertMaroon,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Live tracking active · $_pingsSent location updates sent '
                              '(${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_statusDetail != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isAlertActive
                            ? ReskueColors.pendingTint
                            : ReskueColors.alertTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            isAlertActive
                                ? Icons.info_outline
                                : Icons.warning_amber_rounded,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusDetail!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              Column(
                children: <Widget>[
                  if (_sending)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Sending alert...',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  HoldSosButton(
                    locked: !_subscribed || isAlertActive,
                    onTriggered: () => _triggerIncident('LIVE_SOS'),
                    onLockedTap: () {
                      setState(() {
                        _statusDetail = isAlertActive
                            ? 'An alert is already active.'
                            : 'Live SOS requires an active plan. Use Test SOS or view emergency numbers.';
                      });
                    },
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (isAlertActive)
                    OutlinedButton.icon(
                      onPressed: _openFalseAlarmDialog,
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text("I'm safe · Cancel alert"),
                    )
                  else if (!_subscribed)
                    ElevatedButton.icon(
                      onPressed: () => _triggerIncident('TEST_SOS'),
                      icon: const Icon(Icons.health_and_safety_outlined),
                      label: const Text('Run monthly Test SOS'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _BadgeTone { ok, pending, alert, muted }

class _StatusBadge extends StatelessWidget {
  final String label;
  final _BadgeTone tone;
  final IconData icon;

  const _StatusBadge({
    required this.label,
    required this.tone,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (tone) {
      case _BadgeTone.ok:
        bg = ReskueColors.successTint;
        fg = ReskueColors.successText;
      case _BadgeTone.pending:
        bg = ReskueColors.pendingTint;
        fg = ReskueColors.textLight;
      case _BadgeTone.alert:
        bg = ReskueColors.alertMaroon;
        fg = Colors.white;
      case _BadgeTone.muted:
        bg = ReskueColors.mutedTint;
        fg = ReskueColors.textSecondaryLight;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyDialTile extends StatelessWidget {
  final String label;
  final String number;
  final IconData icon;

  const _EmergencyDialTile({
    required this.label,
    required this.number,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: ReskueColors.alertMaroon),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(number),
      trailing: IconButton(
        icon: const Icon(Icons.call),
        onPressed: () async {
          final uri = Uri(scheme: 'tel', path: number);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri);
          }
        },
      ),
    );
  }
}