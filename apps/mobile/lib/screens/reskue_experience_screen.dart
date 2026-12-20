// ignore_for_file: curly_braces_in_flow_control_structures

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
import 'auth_flow_screens.dart';

Color _surface(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? ReskueColors.surfaceDark
    : ReskueColors.surfaceLight;

Color _appBackground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? ReskueColors.bgAppDark
    : ReskueColors.bgAppLight;

Color _secondaryText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? ReskueColors.textSecondaryDark
    : ReskueColors.textSecondaryLight;

Color _border(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? ReskueColors.borderSubtleDark
    : ReskueColors.borderSubtleLight;

class ReskueExperienceScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleDark;
  final SessionAccount account;
  final VoidCallback onSignOut;

  const ReskueExperienceScreen({
    super.key,
    required this.isDark,
    required this.onToggleDark,
    required this.account,
    required this.onSignOut,
  });

  @override
  State<ReskueExperienceScreen> createState() => _ReskueExperienceScreenState();
}

class _ReskueExperienceScreenState extends State<ReskueExperienceScreen> {
  final IncidentApiService _api = IncidentApiService();
  final LocationWsService _ws = LocationWsService();

  late final bool _hasLiveProtection;
  CreatedIncident? _activeIncident;
  String? _incidentStatus;
  String? _statusDetail;
  bool _sending = false;
  bool _weakGps = false;
  bool _networkFallbackNeeded = false;
  double _lat = -26.125;
  double _lng = 28.235;
  double? _lastAccuracy;
  int _pingsSent = 0;
  int _queuedPings = 0;
  int _verificationSecondsLeft = 0;

  Timer? _pingTimer;
  Timer? _verificationTimer;
  StreamSubscription? _wsSubscription;

  final List<_AlertHistoryItem> _history = <_AlertHistoryItem>[];

  bool get _isAlertActive {
    final String? status = _incidentStatus;
    return _activeIncident != null &&
        status != 'FALSE_ALARM' &&
        status != 'RESOLVED';
  }

  String get _activeUserId => _hasLiveProtection
      ? AppConfig.subscribedB2cUserId
      : AppConfig.unsubscribedB2cUserId;

  @override
  void initState() {
    super.initState();
    _hasLiveProtection = widget.account.hasLiveSos;
    _ws.connect();
    _wsSubscription = _ws.events.listen(_handleWsEvent);
    _refreshCurrentPosition(silent: true);
  }

  @override
  void dispose() {
    _pingTimer?.cancel();
    _verificationTimer?.cancel();
    _wsSubscription?.cancel();
    _ws.dispose();
    super.dispose();
  }

  void _handleWsEvent(dynamic rawEvent) {
    if (rawEvent is! Map) return;
    final Map<String, dynamic> event = Map<String, dynamic>.from(rawEvent);
    final String? type = event['event'] as String?;

    if (type == 'location.queued') {
      if (!mounted) return;
      setState(() {
        _queuedPings = (event['queued'] as num?)?.toInt() ?? _queuedPings;
      });
      return;
    }

    if (type == 'location.ack') {
      final String? incidentId = event['incidentId'] as String?;
      if (incidentId == _activeIncident?.incidentId && mounted) {
        setState(() {
          _pingsSent += 1;
          _queuedPings = 0;
        });
      }
      return;
    }

    if (type == 'ws.closed' || type == 'ws.error') {
      if (_isAlertActive && mounted) {
        setState(() {
          _statusDetail =
              'Live channel reconnecting. Location updates will queue briefly.';
        });
      }
      return;
    }

    final String? eventIncidentId = event['incidentId'] as String?;
    if (_activeIncident == null ||
        eventIncidentId != _activeIncident!.incidentId) {
      return;
    }

    if (type == 'incident.escalated') {
      _verificationTimer?.cancel();
      if (!mounted) return;
      setState(() {
        _incidentStatus = 'ESCALATED_NO_RESPONSE';
        _statusDetail =
            'No answer within the verification window. Priority escalation is active.';
      });
      return;
    }

    if (type == 'incident.updated') {
      final String? nextStatus = event['status'] as String?;
      if (!mounted || nextStatus == null) return;

      final bool closed =
          nextStatus == 'FALSE_ALARM' || nextStatus == 'RESOLVED';
      setState(() {
        _incidentStatus = nextStatus;
        _statusDetail = _descriptionForStatus(nextStatus);
      });

      if (closed) {
        _stopTracking();
        _history.insert(
          0,
          _AlertHistoryItem(
            title: _activeIncident?.incidentType == 'TEST_SOS'
                ? 'Test SOS'
                : 'Live SOS',
            subtitle: 'Closed by response workflow',
            status: nextStatus == 'RESOLVED' ? 'Resolved' : 'False alarm',
          ),
        );
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (!mounted) return;
          setState(() {
            _activeIncident = null;
            _incidentStatus = null;
          });
        });
      }
    }
  }

  String _descriptionForStatus(String status) {
    switch (status) {
      case 'PENDING_VERIFICATION':
        return 'Alert received. The call centre is verifying your emergency.';
      case 'DISPATCH_CONFIRMED':
        return 'Emergency confirmed. Dispatch is being coordinated.';
      case 'ESCALATED_NO_RESPONSE':
        return 'Verification timed out. The alert has been escalated automatically.';
      case 'PARTNER_ASSIGNED':
        return 'A response partner has been assigned.';
      case 'UNIT_EN_ROUTE':
        return 'A response unit is on the way. Keep your phone nearby.';
      case 'UNIT_ON_SCENE':
        return 'Help has arrived at your location.';
      case 'FALSE_ALARM':
        return 'Alert closed as a verified false alarm.';
      case 'RESOLVED':
        return 'Incident resolved. Live location tracking has stopped.';
      default:
        return 'Emergency response is active.';
    }
  }

  Future<void> _refreshCurrentPosition({bool silent = false}) async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _weakGps = true);
        if (!silent)
          _showToast('Turn on Location Services for the best response.');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _weakGps = true);
        if (!silent) {
          _showToast(
            permission == LocationPermission.deniedForever
                ? 'Location permission is disabled in Settings.'
                : 'Location permission is required for live response.',
          );
        }
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = position.latitude;
        _lng = position.longitude;
        _lastAccuracy = position.accuracy;
        _weakGps = position.accuracy > 50;
      });
    } catch (_) {
      final Position? lastKnown = await Geolocator.getLastKnownPosition();
      if (!mounted) return;
      if (lastKnown != null) {
        setState(() {
          _lat = lastKnown.latitude;
          _lng = lastKnown.longitude;
          _lastAccuracy = lastKnown.accuracy;
          _weakGps = true;
        });
      } else {
        setState(() => _weakGps = true);
      }
    }
  }

  Future<void> _triggerIncident(String incidentType) async {
    if (_sending || _isAlertActive) return;
    if (incidentType == 'LIVE_SOS' && !_hasLiveProtection) {
      await _showLockedSheet();
      return;
    }

    setState(() {
      _sending = true;
      _networkFallbackNeeded = false;
      _statusDetail = null;
    });

    await _refreshCurrentPosition(silent: true);

    try {
      final CreatedIncident created = await _api.createIncident(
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
        _statusDetail = created.matchedPartner == null
            ? _descriptionForStatus(created.status)
            : 'Connected to ${created.matchedPartner!.partnerName} · ${created.matchedPartner!.zoneName}';
        _pingsSent = 0;
        _queuedPings = 0;
        _verificationSecondsLeft = 25;
      });

      _history.insert(
        0,
        _AlertHistoryItem(
          title: incidentType == 'TEST_SOS' ? 'Test SOS' : 'Live SOS',
          subtitle: 'Triggered just now',
          status: 'Active',
        ),
      );
      _startBreadcrumbStream(created.incidentId);
      _startVerificationCountdown(25);
    } on ApiException catch (error) {
      if (!mounted) return;
      final bool networkFailure =
          error.code == 'NETWORK_TIMEOUT' ||
          error.code == 'NETWORK_UNAVAILABLE';
      setState(() {
        _networkFallbackNeeded = networkFailure;
        _statusDetail = networkFailure
            ? 'Mobile data did not acknowledge the alert. Call an emergency number now.'
            : '${error.code}: ${error.message}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _networkFallbackNeeded = true;
        _statusDetail = 'Unable to reach the emergency service: $error';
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
    });
  }

  void _startVerificationCountdown(int seconds) {
    _verificationTimer?.cancel();
    setState(() => _verificationSecondsLeft = seconds);
    _verificationTimer = Timer.periodic(const Duration(seconds: 1), (
      Timer timer,
    ) {
      if (!mounted || _incidentStatus != 'PENDING_VERIFICATION') {
        timer.cancel();
        return;
      }
      if (_verificationSecondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _verificationSecondsLeft = 0;
          _statusDetail =
              'Verification window elapsed. Waiting for the server escalation state.';
        });
        return;
      }
      setState(() => _verificationSecondsLeft -= 1);
    });
  }

  void _stopTracking() {
    _pingTimer?.cancel();
    _verificationTimer?.cancel();
    _queuedPings = 0;
  }

  Future<void> _openFalseAlarmSheet() async {
    final CreatedIncident? incident = _activeIncident;
    if (incident == null) return;

    final TextEditingController verificationController =
        TextEditingController();
    final TextEditingController notesController = TextEditingController();
    String? errorText;
    bool submitting = false;

    final bool? closed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  20,
                  18,
                  MediaQuery.of(context).viewInsets.bottom + 18,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'Are you safe?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'To stand down responders, verify the last 4 digits of your ID/passport or your 4-digit security PIN.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: _secondaryText(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: verificationController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: InputDecoration(
                        labelText: 'Verification digits',
                        counterText: '',
                        errorText: errorText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Reason / note (optional)',
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              final String verification = verificationController
                                  .text
                                  .trim();
                              if (!RegExp(r'^\d{4}$').hasMatch(verification)) {
                                setSheetState(() {
                                  errorText = 'Enter exactly 4 digits.';
                                });
                                return;
                              }

                              setSheetState(() {
                                submitting = true;
                                errorText = null;
                              });
                              try {
                                await _api.markFalseAlarm(
                                  incidentId: incident.incidentId,
                                  nationalIdLast4: verification,
                                  notes: notesController.text.trim(),
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop(true);
                                }
                              } on ApiException catch (error) {
                                setSheetState(() {
                                  submitting = false;
                                  errorText = error.message;
                                });
                              }
                            },
                      child: Text(
                        submitting ? 'Verifying...' : "Yes, I'm safe",
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: submitting
                          ? null
                          : () => Navigator.of(sheetContext).pop(false),
                      child: const Text('No, keep help active'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    verificationController.dispose();
    notesController.dispose();

    if (closed == true && mounted) {
      _stopTracking();
      setState(() {
        _activeIncident = null;
        _incidentStatus = null;
        _statusDetail = 'Alert cancelled after verification.';
      });
      _showToast('Responders notified that you are safe.');
    }
  }

  Future<void> _showLockedSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Live SOS is locked',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  'This account does not currently have live protection. You can still use Test SOS where eligible or call a national emergency number.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: _secondaryText(sheetContext),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _showEmergencyNumbersSheet();
                  },
                  icon: const Icon(Icons.phone_in_talk_outlined),
                  label: const Text('SA emergency numbers'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEmergencyNumbersSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        return const SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'South African emergency numbers',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 10),
                _EmergencyDialTile(
                  label: 'Mobile emergency',
                  number: '112',
                  icon: Icons.sos_outlined,
                ),
                _EmergencyDialTile(
                  label: 'SAPS Police',
                  number: '10111',
                  icon: Icons.local_police_outlined,
                ),
                _EmergencyDialTile(
                  label: 'Emergency Medical Services',
                  number: '10177',
                  icon: Icons.medical_services_outlined,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showHistorySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        final List<_AlertHistoryItem> items = List<_AlertHistoryItem>.from(
          _history,
        );
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Alert history',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Text(
                    'No alerts in this session.',
                    style: TextStyle(color: _secondaryText(context)),
                  )
                else
                  ...items
                      .take(5)
                      .map(
                        (_AlertHistoryItem item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _InfoBox(
                            child: Row(
                              children: <Widget>[
                                const Icon(Icons.history, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        item.subtitle,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: _secondaryText(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _StatusPill(
                                  label: item.status,
                                  tone: _PillTone.neutral,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showProfileSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Profile',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                _ProfileRow(label: 'Name', value: widget.account.fullName),
                _ProfileRow(label: 'Mobile', value: widget.account.phoneE164),
                _ProfileRow(
                  label: 'Account',
                  value: widget.account.organizationName ?? 'Individual',
                ),
                _ProfileRow(
                  label: 'Protection',
                  value: _hasLiveProtection ? 'Active' : 'Free / test only',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _callMatchedPartner() async {
    final String? phone = _activeIncident?.matchedPartner?.controlRoomPhoneE164;
    if (phone == null || phone.isEmpty) {
      await _showEmergencyNumbersSheet();
      return;
    }
    final Uri uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _showToast('Unable to open the phone dialler.');
    }
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      endDrawer: _buildDrawer(context),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const ReskueWordmark(),
        actions: <Widget>[
          _HeaderIconButton(
            tooltip: widget.isDark ? 'Use light mode' : 'Use night mode',
            icon: widget.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            onPressed: widget.onToggleDark,
          ),
          const SizedBox(width: 8),
          Builder(
            builder: (BuildContext context) => _HeaderIconButton(
              tooltip: 'Menu',
              icon: Icons.menu_rounded,
              onPressed: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
          const SizedBox(width: 20),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: _sending
              ? _buildSendingView()
              : _isAlertActive
              ? _buildTrackingView()
              : _buildHomeView(),
        ),
      ),
    );
  }

  Widget _buildHomeView() {
    final _PillTone planTone = _hasLiveProtection
        ? _PillTone.success
        : _PillTone.neutral;
    final String planLabel = _hasLiveProtection ? 'Covered' : 'Free';

    return LayoutBuilder(
      key: const ValueKey<String>('home'),
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 34),
            child: IntrinsicHeight(
              child: Column(
                children: <Widget>[
                  _StatusPill(label: planLabel, tone: planTone),
                  if (_statusDetail != null) ...<Widget>[
                    const SizedBox(height: 10),
                    _StatusBanner(
                      message: _statusDetail!,
                      warning: _networkFallbackNeeded,
                    ),
                  ],
                  if (_networkFallbackNeeded) ...<Widget>[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _showEmergencyNumbersSheet,
                      icon: const Icon(Icons.phone_in_talk_outlined, size: 18),
                      label: const Text('Call an emergency number'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _VictimMapCard(
                    height: 152,
                    lat: _lat,
                    lng: _lng,
                    accuracyMeters: _lastAccuracy,
                    weakGps: _weakGps,
                    partnerLabel: 'Coverage checked by server',
                    onRefresh: () => _refreshCurrentPosition(silent: false),
                  ),
                  const Spacer(),
                  const SizedBox(height: 16),
                  HoldSosButton(
                    locked: !_hasLiveProtection,
                    onTriggered: () => _triggerIncident('LIVE_SOS'),
                    onLockedTap: _showLockedSheet,
                    subtitle: _hasLiveProtection
                        ? 'Hold 1.5 s'
                        : 'Protection required',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _hasLiveProtection
                        ? 'Press & hold 1.5 s for live response'
                        : 'Live SOS requires active protection',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: _secondaryText(context),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 18),
                  if (_hasLiveProtection)
                    _InfoBox(
                      background: _appBackground(context),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.verified_user_outlined,
                            color: ReskueColors.sentGreen,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Covered by ${widget.account.organizationName}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${widget.account.fullName} · ${widget.account.phoneE164}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _secondaryText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _showProfileSheet,
                            child: const Text('View'),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () => _triggerIncident('TEST_SOS'),
                          icon: const Icon(
                            Icons.check_circle_outline,
                            size: 18,
                          ),
                          label: const Text('Test SOS'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _showEmergencyNumbersSheet,
                          icon: const Icon(
                            Icons.phone_in_talk_outlined,
                            size: 18,
                          ),
                          label: const Text('SA emergency numbers'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSendingView() {
    return Padding(
      key: const ValueKey<String>('sending'),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
      child: Column(
        children: <Widget>[
          const Spacer(),
          if (_weakGps)
            const _StatusPill(label: 'Weak GPS', tone: _PillTone.pending),
          if (_weakGps) const SizedBox(height: 12),
          Text(
            _weakGps ? 'Using best available location' : 'Sending alert...',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 18),
          const SizedBox(
            width: 152,
            height: 152,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.35, -0.30),
                  colors: <Color>[
                    Color(0xFF942530),
                    ReskueColors.alertMaroon,
                    ReskueColors.alertPressed,
                  ],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x577A1B24),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  'Sending',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _weakGps
                ? 'Last-known or reduced-accuracy coordinates will be sent.'
                : 'Location and emergency profile are being submitted.',
            textAlign: TextAlign.center,
            style: TextStyle(
              height: 1.6,
              fontSize: 12.5,
              color: _secondaryText(context),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildTrackingView() {
    final CreatedIncident incident = _activeIncident!;
    final String status = _incidentStatus ?? incident.status;
    final bool pending = status == 'PENDING_VERIFICATION';

    return SingleChildScrollView(
      key: const ValueKey<String>('tracking'),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.center,
            child: _StatusPill(
              label: pending && _verificationSecondsLeft > 0
                  ? 'Verification · ${_verificationSecondsLeft}s'
                  : _humanStatus(status),
              tone: status == 'ESCALATED_NO_RESPONSE'
                  ? _PillTone.alert
                  : status == 'PENDING_VERIFICATION'
                  ? _PillTone.pending
                  : _PillTone.success,
            ),
          ),
          const SizedBox(height: 12),
          _VictimMapCard(
            height: 240,
            lat: _lat,
            lng: _lng,
            accuracyMeters: _lastAccuracy,
            weakGps: _weakGps,
            tracking: true,
            partnerLabel:
                incident.matchedPartner?.partnerName ?? 'Matching responder',
            onRefresh: () => _refreshCurrentPosition(silent: false),
          ),
          const SizedBox(height: 10),
          _InfoBox(
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 21,
                  backgroundColor: ReskueColors.tintProgress,
                  child: const Icon(
                    Icons.shield_outlined,
                    color: ReskueColors.sentGreen,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        incident.matchedPartner?.partnerName ??
                            'Response partner',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        incident.matchedPartner?.zoneName ??
                            'Coverage assignment in progress',
                        style: TextStyle(
                          fontSize: 12,
                          color: _secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    onPressed: _callMatchedPartner,
                    icon: const Icon(Icons.call_outlined, size: 17),
                    label: const Text('Call'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _InfoBox(
            background: _appBackground(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    const _MiniStatusChip(label: 'Received', complete: true),
                    _MiniStatusChip(
                      label: 'Verified',
                      complete:
                          status != 'PENDING_VERIFICATION' &&
                          status != 'ESCALATED_NO_RESPONSE',
                    ),
                    _MiniStatusChip(
                      label: status == 'ESCALATED_NO_RESPONSE'
                          ? 'Escalated'
                          : 'Responding',
                      complete:
                          status == 'PARTNER_ASSIGNED' ||
                          status == 'UNIT_EN_ROUTE' ||
                          status == 'UNIT_ON_SCENE',
                      warning: status == 'ESCALATED_NO_RESPONSE',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _statusDetail ?? _descriptionForStatus(status),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: _secondaryText(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _queuedPings > 0
                      ? '$_queuedPings location update(s) queued while reconnecting.'
                      : 'Live location acknowledged $_pingsSent time(s).',
                  style: TextStyle(
                    fontSize: 11,
                    color: _secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _callMatchedPartner,
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: const Text('Call'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openFalseAlarmSheet,
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text("I'm safe"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Drawer _buildDrawer(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width * 0.82;
    return Drawer(
      width: width.clamp(280.0, 340.0).toDouble(),
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 22,
                  backgroundColor: ReskueColors.tintClosed,
                  child: Text(
                    _initials(widget.account.fullName),
                    style: const TextStyle(
                      color: ReskueColors.alertMaroon,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.account.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.account.organizationName ??
                            widget.account.phoneE164,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            _DrawerItem(
              icon: Icons.badge_outlined,
              title: 'Profile & responder info',
              onTap: () {
                Navigator.of(context).pop();
                _showProfileSheet();
              },
            ),
            _DrawerItem(
              icon: Icons.verified_user_outlined,
              title: 'Protection',
              subtitle: _hasLiveProtection ? 'Active' : 'Free · Test SOS only',
              onTap: () {
                Navigator.of(context).pop();
                if (!_hasLiveProtection) _showLockedSheet();
              },
            ),
            _DrawerItem(
              icon: Icons.history_outlined,
              title: 'Alert history',
              subtitle: '${_history.length} this session',
              onTap: () {
                Navigator.of(context).pop();
                _showHistorySheet();
              },
            ),
            _DrawerItem(
              icon: Icons.phone_in_talk_outlined,
              title: 'SA emergency numbers',
              onTap: () {
                Navigator.of(context).pop();
                _showEmergencyNumbersSheet();
              },
            ),
            _DrawerItem(
              icon: widget.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              title: 'Night mode',
              trailing: Switch(
                value: widget.isDark,
                onChanged: (_) => widget.onToggleDark(),
              ),
              onTap: widget.onToggleDark,
            ),
            const SizedBox(height: 8),
            const Divider(),
            _DrawerItem(
              icon: Icons.logout,
              title: 'Sign out',
              danger: true,
              onTap: () {
                Navigator.of(context).pop();
                _stopTracking();
                widget.onSignOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  String _humanStatus(String status) {
    switch (status) {
      case 'PENDING_VERIFICATION':
        return 'Verifying';
      case 'DISPATCH_CONFIRMED':
        return 'Dispatch confirmed';
      case 'ESCALATED_NO_RESPONSE':
        return 'Priority escalation';
      case 'PARTNER_ASSIGNED':
        return 'Responder assigned';
      case 'UNIT_EN_ROUTE':
        return 'Responder on the way';
      case 'UNIT_ON_SCENE':
        return 'Help has arrived';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  String _initials(String value) {
    final List<String> parts = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'RM';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _HeaderIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(color: _border(context)),
          ),
          backgroundColor: _surface(context),
        ),
        icon: Icon(icon, size: 19),
        onPressed: onPressed,
      ),
    );
  }
}

enum _PillTone { success, pending, neutral, alert }

class _StatusPill extends StatelessWidget {
  final String label;
  final _PillTone tone;

  const _StatusPill({required this.label, required this.tone});

  @override
  Widget build(BuildContext context) {
    late final Color background;
    late final Color foreground;
    late final Color border;

    switch (tone) {
      case _PillTone.success:
        background = ReskueColors.tintProgress;
        foreground = ReskueColors.sentGreen;
        border = ReskueColors.sentGreen.withValues(alpha: 0.45);
        break;
      case _PillTone.pending:
        background = ReskueColors.tintPending;
        foreground = Theme.of(context).colorScheme.onSurface;
        border = ReskueColors.pendingAmber.withValues(alpha: 0.55);
        break;
      case _PillTone.alert:
        background = ReskueColors.alertMaroon;
        foreground = Colors.white;
        border = ReskueColors.alertMaroon;
        break;
      case _PillTone.neutral:
        background = _appBackground(context);
        foreground = _secondaryText(context);
        border = _border(context);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final String message;
  final bool warning;

  const _StatusBanner({required this.message, this.warning = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warning ? ReskueColors.tintPending : _appBackground(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: warning
              ? ReskueColors.pendingAmber.withValues(alpha: 0.55)
              : _border(context),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            warning ? Icons.warning_amber_rounded : Icons.info_outline,
            size: 18,
            color: warning
                ? ReskueColors.pendingAmber
                : _secondaryText(context),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final Widget child;
  final Color? background;

  const _InfoBox({required this.child, this.background});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background ?? _surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border(context)),
      ),
      child: child,
    );
  }
}

class _VictimMapCard extends StatelessWidget {
  final double height;
  final double lat;
  final double lng;
  final double? accuracyMeters;
  final bool weakGps;
  final bool tracking;
  final String partnerLabel;
  final VoidCallback onRefresh;

  const _VictimMapCard({
    required this.height,
    required this.lat,
    required this.lng,
    required this.accuracyMeters,
    required this.weakGps,
    required this.partnerLabel,
    required this.onRefresh,
    this.tracking = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF242B33) : const Color(0xFFE9EEF3),
          border: Border.all(color: _border(context)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: _TelemetryMapPainter(dark: dark, tracking: tracking),
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: _MapChip(
                child: Text(
                  '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)} · ±${(accuracyMeters ?? 0).round()} m',
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: _MapChip(
                onTap: onRefresh,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.my_location, size: 13),
                    SizedBox(width: 4),
                    Text('GPS'),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 9,
              child: _MapChip(child: Text(partnerLabel)),
            ),
            if (weakGps)
              const Positioned(
                right: 10,
                bottom: 9,
                child: _MapChip(warning: true, child: Text('Weak GPS')),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapChip extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool warning;

  const _MapChip({required this.child, this.onTap, this.warning = false});

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: warning
            ? const Color(0xFFFFF3D0)
            : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: warning
              ? ReskueColors.pendingAmber.withValues(alpha: 0.55)
              : const Color(0xFFE2E6EB),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: ReskueColors.textPrimaryLight,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        child: IconTheme(
          data: const IconThemeData(color: ReskueColors.textPrimaryLight),
          child: child,
        ),
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: content,
    );
  }
}

class _TelemetryMapPainter extends CustomPainter {
  final bool dark;
  final bool tracking;

  const _TelemetryMapPainter({required this.dark, required this.tracking});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint road = Paint()
      ..color = dark ? const Color(0xFF39424C) : Colors.white
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final Paint minor = Paint()
      ..color = dark ? const Color(0xFF313943) : const Color(0xFFDCE3EA)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(-10, size.height * .28),
      Offset(size.width + 10, size.height * .22),
      road,
    );
    canvas.drawLine(
      Offset(-10, size.height * .74),
      Offset(size.width + 10, size.height * .80),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .28, -10),
      Offset(size.width * .23, size.height + 10),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .74, -10),
      Offset(size.width * .80, size.height + 10),
      road,
    );
    canvas.drawLine(
      Offset(0, size.height * .52),
      Offset(size.width, size.height * .48),
      minor,
    );

    final Offset victim = Offset(size.width * .72, size.height * .34);
    final Offset responder = Offset(size.width * .28, size.height * .73);

    if (tracking) {
      final Paint path = Paint()
        ..color = ReskueColors.alertMaroon.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      final Path route = Path()
        ..moveTo(responder.dx, responder.dy)
        ..quadraticBezierTo(
          size.width * .50,
          size.height * .52,
          victim.dx,
          victim.dy,
        );
      canvas.drawPath(route, path);
    }

    canvas.drawCircle(
      victim,
      22,
      Paint()..color = ReskueColors.alertMaroon.withValues(alpha: 0.18),
    );
    canvas.drawCircle(victim, 7.5, Paint()..color = ReskueColors.alertMaroon);
    canvas.drawCircle(
      victim,
      8.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    canvas.drawCircle(
      responder,
      tracking ? 14 : 10,
      Paint()..color = ReskueColors.sentGreen.withValues(alpha: 0.18),
    );
    canvas.drawCircle(responder, 7, Paint()..color = ReskueColors.sentGreen);
    canvas.drawCircle(
      responder,
      8,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TelemetryMapPainter oldDelegate) {
    return oldDelegate.dark != dark || oldDelegate.tracking != tracking;
  }
}

class _MiniStatusChip extends StatelessWidget {
  final String label;
  final bool complete;
  final bool warning;

  const _MiniStatusChip({
    required this.label,
    required this.complete,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color background = warning
        ? ReskueColors.tintPending
        : complete
        ? ReskueColors.sentGreen
        : _surface(context);
    final Color foreground = warning
        ? Theme.of(context).colorScheme.onSurface
        : complete
        ? Colors.white
        : _secondaryText(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: warning
              ? ReskueColors.pendingAmber.withValues(alpha: 0.55)
              : complete
              ? ReskueColors.sentGreen
              : _border(context),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;
  final bool danger;

  const _DrawerItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = danger
        ? ReskueColors.alertMaroon
        : Theme.of(context).colorScheme.onSurface;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: color, size: 21),
      title: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(fontSize: 11, color: _secondaryText(context)),
            ),
      trailing: trailing ?? const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: _secondaryText(context)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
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
        tooltip: 'Call $number',
        icon: const Icon(Icons.call_outlined),
        onPressed: () async {
          final Uri uri = Uri(scheme: 'tel', path: number);
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
      ),
    );
  }
}

class _AlertHistoryItem {
  final String title;
  final String subtitle;
  final String status;

  const _AlertHistoryItem({
    required this.title,
    required this.subtitle,
    required this.status,
  });
}
