import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../design/reskue_design.dart';
import '../models/incident_models.dart';
import '../services/incident_api_service.dart';
import '../services/location_ws_service.dart';
import '../theme/reskue_theme.dart';
import '../widgets/hold_sos_button.dart';
import '../widgets/reskue_modern_components.dart';
import '../widgets/reskue_wordmark.dart';
import 'auth_flow_screens.dart';

class ReskueDesignLockScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleDark;
  final SessionAccount account;
  final VoidCallback onSignOut;

  const ReskueDesignLockScreen({
    super.key,
    required this.isDark,
    required this.onToggleDark,
    required this.account,
    required this.onSignOut,
  });

  @override
  State<ReskueDesignLockScreen> createState() => _ReskueDesignLockScreenState();
}

class _ReskueDesignLockScreenState extends State<ReskueDesignLockScreen> {
  final IncidentApiService _api = IncidentApiService();
  final LocationWsService _ws = LocationWsService();

  late final bool _hasLiveProtection;

  CreatedIncident? _activeIncident;
  String? _incidentStatus;
  String? _notice;
  bool _noticeIsWarning = false;
  bool _sending = false;
  bool _weakGps = false;
  bool _locationServiceEnabled = false;
  bool _dialerAvailable = false;

  LocationPermission _locationPermission = LocationPermission.denied;
  double? _latitude;
  double? _longitude;
  double? _accuracyMeters;
  int _acknowledgedLocationUpdates = 0;
  int _verificationSecondsLeft = 0;

  Timer? _trackingTimer;
  Timer? _verificationTimer;
  StreamSubscription<dynamic>? _wsSubscription;

  bool get _incidentActive {
    final String? status = _incidentStatus;
    return _activeIncident != null &&
        status != 'FALSE_ALARM' &&
        status != 'RESOLVED';
  }

  String get _sessionUserId => _hasLiveProtection
      ? AppConfig.subscribedB2cUserId
      : AppConfig.unsubscribedB2cUserId;

  bool get _locationAllowed =>
      _locationPermission == LocationPermission.always ||
      _locationPermission == LocationPermission.whileInUse;

  String get _locationPermissionLabel =>
      _locationAllowed ? 'Allowed' : 'Needs access';

  @override
  void initState() {
    super.initState();
    _hasLiveProtection = widget.account.hasLiveSos;
    _ws.connect();
    _wsSubscription = _ws.events.listen(_handleWsEvent);
    _refreshReadiness();
    _refreshLocation(requestPermission: false);
  }

  @override
  void dispose() {
    _trackingTimer?.cancel();
    _verificationTimer?.cancel();
    _wsSubscription?.cancel();
    _ws.dispose();
    super.dispose();
  }

  Future<void> _refreshReadiness() async {
    final bool servicesEnabled = await Geolocator.isLocationServiceEnabled();
    final LocationPermission locationPermission =
        await Geolocator.checkPermission();
    final bool dialerAvailable =
        await canLaunchUrl(Uri(scheme: 'tel', path: '112'));

    if (!mounted) {
      return;
    }

    setState(() {
      _locationServiceEnabled = servicesEnabled;
      _locationPermission = locationPermission;
      _dialerAvailable = dialerAvailable;
    });
  }

  Future<void> _refreshLocation({
    required bool requestPermission,
    bool showFeedback = false,
  }) async {
    try {
      final bool servicesEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted) {
        return;
      }
      setState(() => _locationServiceEnabled = servicesEnabled);

      if (!servicesEnabled) {
        if (showFeedback) {
          _showToast('Turn on Location Services to share your real position.');
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }

      if (!mounted) {
        return;
      }
      setState(() => _locationPermission = permission);

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (showFeedback) {
          _showToast(
            permission == LocationPermission.deniedForever
                ? 'Location access is disabled in Settings.'
                : 'Location access is required to send a real SOS location.',
          );
        }
        return;
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 7),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }

      if (!mounted) {
        return;
      }

      if (position == null) {
        setState(() {
          _weakGps = true;
          _latitude = null;
          _longitude = null;
          _accuracyMeters = null;
        });
        if (showFeedback) {
          _showToast('A real GPS fix is not available yet.');
        }
        return;
      }

      final Position validPosition = position;

      setState(() {
        _latitude = validPosition.latitude;
        _longitude = validPosition.longitude;
        _accuracyMeters = validPosition.accuracy;
        _weakGps = validPosition.accuracy > 50;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _weakGps = true);
      if (showFeedback) {
        _showToast('Unable to refresh your location right now.');
      }
    } finally {
      await _refreshReadiness();
    }
  }

  Future<void> _resolveLocationAccess() async {
    final bool servicesEnabled = await Geolocator.isLocationServiceEnabled();
    if (!servicesEnabled) {
      await Geolocator.openLocationSettings();
      await _refreshReadiness();
      return;
    }

    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      await _refreshReadiness();
      return;
    }

    await _refreshLocation(requestPermission: true, showFeedback: true);
  }

  void _handleWsEvent(dynamic rawEvent) {
    if (rawEvent is! Map) {
      return;
    }

    final Map<String, dynamic> event =
        Map<String, dynamic>.from(rawEvent);
    final String? type = event['event'] as String?;

    if (type == 'location.ack') {
      final String? incidentId = event['incidentId'] as String?;
      if (incidentId == _activeIncident?.incidentId && mounted) {
        setState(() => _acknowledgedLocationUpdates += 1);
      }
      return;
    }

    if (type == 'ws.closed' || type == 'ws.error') {
      if (_incidentActive && mounted) {
        setState(() {
          _noticeIsWarning = true;
          _notice =
              'Live incident updates disconnected. Keep this screen open and use the call action if you need immediate voice contact.';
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
      if (!mounted) {
        return;
      }
      setState(() {
        _incidentStatus = 'ESCALATED_NO_RESPONSE';
        _noticeIsWarning = true;
        _notice = _descriptionForStatus('ESCALATED_NO_RESPONSE');
      });
      return;
    }

    if (type == 'incident.updated') {
      final String? nextStatus = event['status'] as String?;
      if (!mounted || nextStatus == null) {
        return;
      }

      final bool closed =
          nextStatus == 'FALSE_ALARM' || nextStatus == 'RESOLVED';
      setState(() {
        _incidentStatus = nextStatus;
        _noticeIsWarning = false;
        _notice = _descriptionForStatus(nextStatus);
      });

      if (closed) {
        _stopTracking();
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (!mounted) {
            return;
          }
          setState(() {
            _activeIncident = null;
            _incidentStatus = null;
            _notice = null;
          });
        });
      }
    }
  }

  Future<void> _triggerIncident(String incidentType) async {
    if (_sending || _incidentActive) {
      return;
    }

    if (incidentType == 'LIVE_SOS' && !_hasLiveProtection) {
      await _showProtectionSheet();
      return;
    }

    setState(() {
      _sending = true;
      _notice = null;
      _noticeIsWarning = false;
    });

    await _refreshLocation(requestPermission: true);

    final double? latitude = _latitude;
    final double? longitude = _longitude;
    if (latitude == null || longitude == null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _sending = false;
        _noticeIsWarning = true;
        _notice =
            'A real location could not be obtained, so the app will not send invented coordinates. Review location access or call an emergency number now.';
      });
      return;
    }

    try {
      final CreatedIncident created = await _api.createIncident(
        userId: _sessionUserId,
        incidentType: incidentType,
        lat: latitude,
        lng: longitude,
        accuracyMeters: _accuracyMeters,
        callMode: incidentType == 'TEST_SOS' ? 'IN_APP_VOIP' : 'DIRECT_PHONE',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _activeIncident = created;
        _incidentStatus = created.status;
        _noticeIsWarning = false;
        _notice = _descriptionForStatus(created.status);
        _acknowledgedLocationUpdates = 0;
        _verificationSecondsLeft = 25;
      });

      _startTracking(created.incidentId);
      _startVerificationCountdown(25);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _noticeIsWarning = true;
        _notice = error.statusCode == 403
            ? 'Live dispatch is not available for this account.'
            : 'The emergency service did not accept the alert: ${error.message}';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _noticeIsWarning = true;
        _notice =
            'The emergency service could not be reached. Use the emergency call action now.';
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  void _startTracking(String incidentId) {
    _trackingTimer?.cancel();
    _trackingTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      await _refreshLocation(requestPermission: false);
      final double? latitude = _latitude;
      final double? longitude = _longitude;
      if (latitude == null || longitude == null) {
        return;
      }
      _ws.sendPing(
        incidentId: incidentId,
        lat: latitude,
        lng: longitude,
        accuracyMeters: _accuracyMeters,
      );
    });
  }

  void _startVerificationCountdown(int seconds) {
    _verificationTimer?.cancel();
    setState(() => _verificationSecondsLeft = seconds);
    _verificationTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted || _incidentStatus != 'PENDING_VERIFICATION') {
        timer.cancel();
        return;
      }
      if (_verificationSecondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _verificationSecondsLeft = 0;
          _notice =
              'The verification window has elapsed. Waiting for the server to publish the next incident state.';
        });
        return;
      }
      setState(() => _verificationSecondsLeft -= 1);
    });
  }

  void _stopTracking() {
    _trackingTimer?.cancel();
    _verificationTimer?.cancel();
  }

  String _descriptionForStatus(String status) {
    switch (status) {
      case 'PENDING_VERIFICATION':
        return 'Your alert has been received and is awaiting verification.';
      case 'DISPATCH_CONFIRMED':
        return 'The emergency has been confirmed and dispatch is being coordinated.';
      case 'ESCALATED_NO_RESPONSE':
        return 'The verification window elapsed. The server escalated the incident automatically.';
      case 'PARTNER_ASSIGNED':
        return 'A response partner has been assigned to your incident.';
      case 'UNIT_EN_ROUTE':
        return 'A response unit is on the way. Keep your phone nearby.';
      case 'UNIT_ON_SCENE':
        return 'The response workflow reports that help is on scene.';
      case 'FALSE_ALARM':
        return 'The alert has been closed as a verified false alarm.';
      case 'RESOLVED':
        return 'The incident is resolved and live tracking has stopped.';
      default:
        return 'Emergency response is active.';
    }
  }

  String _humanStatus(String status) {
    switch (status) {
      case 'PENDING_VERIFICATION':
        return 'Verification in progress';
      case 'DISPATCH_CONFIRMED':
        return 'Dispatch confirmed';
      case 'ESCALATED_NO_RESPONSE':
        return 'Priority escalation';
      case 'PARTNER_ASSIGNED':
        return 'Response partner assigned';
      case 'UNIT_EN_ROUTE':
        return 'Response unit en route';
      case 'UNIT_ON_SCENE':
        return 'Help on scene';
      case 'FALSE_ALARM':
        return 'False alarm closed';
      case 'RESOLVED':
        return 'Resolved';
      default:
        return status.replaceAll('_', ' ').toLowerCase();
    }
  }

  Future<void> _openFalseAlarmSheet() async {
    final CreatedIncident? incident = _activeIncident;
    if (incident == null) {
      return;
    }

    final TextEditingController verificationController = TextEditingController();
    final TextEditingController notesController = TextEditingController();
    String? errorText;
    bool submitting = false;

    final bool? closed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  4,
                  20,
                  MediaQuery.of(context).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text('Confirm you are safe', style: context.reskueTitleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Stopping a live response requires a 4-digit verification value. This helps protect against accidental or coerced cancellation.',
                      style: context.reskueCaption,
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: verificationController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: const InputDecoration(
                        labelText: 'Last 4 ID digits / security PIN',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                      ),
                    ),
                    if (errorText != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          color: ReskueColors.alertMaroon,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              final String verification =
                                  verificationController.text.trim();
                              if (!RegExp(r'^\d{4}$').hasMatch(verification)) {
                                setSheetState(() {
                                  errorText = 'Enter exactly 4 digits to continue.';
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
                              } catch (_) {
                                setSheetState(() {
                                  submitting = false;
                                  errorText =
                                      'Unable to verify the cancellation request.';
                                });
                              }
                            },
                      child: Text(submitting ? 'Verifying...' : 'Yes, I am safe'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: submitting
                          ? null
                          : () => Navigator.of(sheetContext).pop(false),
                      child: const Text('Keep emergency active'),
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
        _noticeIsWarning = false;
        _notice = 'The false-alarm request was verified and submitted.';
      });
    }
  }

  Future<void> _showProtectionSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Live SOS is not enabled', style: context.reskueTitleMedium),
                const SizedBox(height: 6),
                Text(
                  'This account can still use Test SOS and national emergency numbers. Live dispatch will be enabled only when the server confirms active protection.',
                  style: context.reskueCaption,
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _showEmergencyNumbersSheet();
                  },
                  icon: const Icon(Icons.phone_in_talk_outlined),
                  label: const Text('Emergency numbers'),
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
      showDragHandle: true,
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('South Africa emergency numbers', style: context.reskueTitleMedium),
                const SizedBox(height: 6),
                Text(
                  'These calls use your phone dialler and remain available independently of ReskueMe coverage.',
                  style: context.reskueCaption,
                ),
                const SizedBox(height: 14),
                _EmergencyNumberTile(
                  icon: Icons.local_police_outlined,
                  label: 'SAPS Police',
                  number: '10111',
                  enabled: _dialerAvailable,
                  onCall: () => _dialNumber('10111'),
                ),
                _EmergencyNumberTile(
                  icon: Icons.medical_services_outlined,
                  label: 'Ambulance / EMS',
                  number: '10177',
                  enabled: _dialerAvailable,
                  onCall: () => _dialNumber('10177'),
                ),
                _EmergencyNumberTile(
                  icon: Icons.sos_outlined,
                  label: 'Mobile emergency',
                  number: '112',
                  enabled: _dialerAvailable,
                  onCall: () => _dialNumber('112'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _dialNumber(String number) async {
    final Uri uri = Uri(scheme: 'tel', path: number);
    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      _showToast('Unable to open the phone dialler.');
    }
  }

  Future<void> _callControlRoom() async {
    final String? phone = _activeIncident?.matchedPartner?.controlRoomPhoneE164;
    if (phone == null || phone.isEmpty) {
      await _showEmergencyNumbersSheet();
      return;
    }
    await _dialNumber(phone);
  }

  Future<void> _showReadinessSheet() async {
    await _refreshReadiness();
    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        final bool locationReady =
            _locationServiceEnabled && _locationAllowed;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Safety readiness', style: context.reskueTitleMedium),
                const SizedBox(height: 6),
                Text(
                  'These statuses are read from this device. ReskueMe does not display simulated permission states.',
                  style: context.reskueCaption,
                ),
                const SizedBox(height: 12),
                ReskueReadinessRow(
                  icon: Icons.location_on_outlined,
                  title: 'Location',
                  description: locationReady
                      ? 'Location Services and app access are available.'
                      : 'Required to send a real position during SOS.',
                  status: locationReady ? 'Ready' : 'Action needed',
                  statusColor:
                      locationReady ? ReskueColors.success : ReskueColors.pending,
                  onTap: () async {
                    Navigator.of(context).pop();
                    await _resolveLocationAccess();
                    await _showReadinessSheet();
                  },
                ),
                Divider(color: context.reskuePalette.border),
                ReskueReadinessRow(
                  icon: Icons.phone_in_talk_outlined,
                  title: 'Emergency calling',
                  description: _dialerAvailable
                      ? 'The phone dialler can be opened from ReskueMe.'
                      : 'No compatible phone dialler was detected.',
                  status: _dialerAvailable ? 'Available' : 'Unavailable',
                  statusColor: _dialerAvailable
                      ? ReskueColors.success
                      : ReskueColors.alertMaroon,
                  onTap: _showEmergencyNumbersSheet,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showToast(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    return Scaffold(
      backgroundColor: palette.background,
      endDrawer: _buildDrawer(context),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildHeader(context),
            Expanded(
              child: AnimatedSwitcher(
                duration: ReskueMotion.normal,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _sending
                    ? _buildSendingView()
                    : _incidentActive
                        ? _buildIncidentView()
                        : _buildHomeView(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Row(
        children: <Widget>[
          const ReskueWordmark(fontSize: 18),
          const Spacer(),
          ReskueHeaderButton(
            icon: widget.isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            tooltip: widget.isDark ? 'Use light mode' : 'Use dark mode',
            onPressed: widget.onToggleDark,
          ),
          const SizedBox(width: 8),
          Builder(
            builder: (BuildContext context) {
              return ReskueHeaderButton(
                icon: Icons.menu_rounded,
                tooltip: 'Menu',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHomeView() {
    final ReskuePalette palette = context.reskuePalette;
    final String accountLabel = widget.account.organizationName?.trim().isNotEmpty == true
        ? widget.account.organizationName!
        : 'Individual account';

    return ListView(
      key: const ValueKey<String>('home'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _hasLiveProtection ? 'Protection is active' : 'Free safety access',
                    style: context.reskueTitleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _hasLiveProtection
                        ? '$accountLabel can activate live emergency response.'
                        : 'Emergency calling and Test SOS remain available.',
                    style: context.reskueCaption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ReskueStatusChip(
              label: _hasLiveProtection ? 'Protected' : 'Free',
              icon: _hasLiveProtection
                  ? Icons.verified_user_outlined
                  : Icons.shield_outlined,
              color: _hasLiveProtection
                  ? ReskueColors.success
                  : palette.secondaryText,
            ),
          ],
        ),
        if (_notice != null) ...<Widget>[
          const SizedBox(height: 16),
          _NoticeCard(message: _notice!, warning: _noticeIsWarning),
        ],
        const SizedBox(height: 18),
        ReskueLocationCard(
          latitude: _latitude,
          longitude: _longitude,
          accuracyMeters: _accuracyMeters,
          weakGps: _weakGps,
          locationServiceEnabled: _locationServiceEnabled,
          permissionLabel: _locationPermissionLabel,
          onRefresh: () => _refreshLocation(
            requestPermission: false,
            showFeedback: true,
          ),
          onPermissionTap: _resolveLocationAccess,
        ),
        const SizedBox(height: 26),
        Center(
          child: HoldSosButton(
            locked: !_hasLiveProtection,
            onTriggered: () => _triggerIncident('LIVE_SOS'),
            onLockedTap: _showProtectionSheet,
            subtitle: _hasLiveProtection
                ? 'Hold 1.5 s'
                : 'Protection required',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _hasLiveProtection
              ? 'Hold for 1.5 seconds to send a live emergency alert.'
              : 'Live dispatch is locked until protection is confirmed.',
          textAlign: TextAlign.center,
          style: context.reskueCaption,
        ),
        const SizedBox(height: 24),
        if (!_hasLiveProtection) ...<Widget>[
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => _triggerIncident('TEST_SOS'),
              icon: const Icon(Icons.health_and_safety_outlined),
              label: const Text('Run Test SOS'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickAction(
                icon: Icons.fact_check_outlined,
                label: 'Safety readiness',
                onTap: _showReadinessSheet,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.phone_in_talk_outlined,
                label: 'Emergency numbers',
                onTap: _showEmergencyNumbersSheet,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ReskueSurfaceCard(
          backgroundColor: palette.surfaceRaised,
          child: Row(
            children: <Widget>[
              Icon(
                Icons.privacy_tip_outlined,
                color: palette.secondaryText,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your device location is read for SOS readiness and live incident tracking. No invented location is shown or sent.',
                  style: context.reskueCaption,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSendingView() {
    final ReskuePalette palette = context.reskuePalette;
    return Padding(
      key: const ValueKey<String>('sending'),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      child: Column(
        children: <Widget>[
          const Spacer(),
          Container(
            width: 184,
            height: 184,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ReskueColors.alertMaroon.withValues(alpha: 0.08),
            ),
            padding: const EdgeInsets.all(18),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(-0.3, -0.3),
                  colors: <Color>[
                    Color(0xFF962B35),
                    ReskueColors.alertMaroon,
                    ReskueColors.alertPressed,
                  ],
                ),
              ),
              child: const Center(
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text('Sending SOS', style: context.reskueTitleLarge),
          const SizedBox(height: 8),
          Text(
            'Waiting for an acknowledgement from the emergency service.',
            textAlign: TextAlign.center,
            style: context.reskueCaption,
          ),
          if (_latitude != null && _longitude != null) ...<Widget>[
            const SizedBox(height: 18),
            ReskueStatusChip(
              label: _accuracyMeters == null
                  ? 'Real location ready'
                  : 'Location ±${_accuracyMeters!.round()} m',
              icon: Icons.my_location_rounded,
              color: _weakGps ? ReskueColors.pending : ReskueColors.success,
            ),
          ],
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _showEmergencyNumbersSheet,
              icon: const Icon(Icons.phone_in_talk_outlined),
              label: const Text('Emergency numbers'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Do not close the app while the emergency request is being submitted.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.secondaryText,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentView() {
    final CreatedIncident incident = _activeIncident!;
    final String status = _incidentStatus ?? incident.status;
    final Color statusColor = reskueStatusColor(status);
    final MatchedPartner? partner = incident.matchedPartner;

    return ListView(
      key: const ValueKey<String>('incident'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Emergency is active', style: context.reskueTitleLarge),
                  const SizedBox(height: 6),
                  Text(
                    'Incident ${incident.incidentId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.reskueCaption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ReskueStatusChip(
              label: _humanStatus(status),
              icon: Icons.emergency_share_outlined,
              color: statusColor,
              solid: status == 'ESCALATED_NO_RESPONSE',
            ),
          ],
        ),
        const SizedBox(height: 18),
        ReskueSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Response progress', style: context.reskueTitleMedium),
              const SizedBox(height: 16),
              ReskueIncidentTimeline(status: status),
              const SizedBox(height: 14),
              Text(_descriptionForStatus(status), style: context.reskueCaption),
              if (status == 'PENDING_VERIFICATION' &&
                  _verificationSecondsLeft > 0) ...<Widget>[
                const SizedBox(height: 10),
                ReskueStatusChip(
                  label: '${_verificationSecondsLeft}s verification window',
                  icon: Icons.timer_outlined,
                  color: ReskueColors.pending,
                ),
              ],
            ],
          ),
        ),
        if (_notice != null) ...<Widget>[
          const SizedBox(height: 12),
          _NoticeCard(message: _notice!, warning: _noticeIsWarning),
        ],
        const SizedBox(height: 12),
        ReskueLocationCard(
          latitude: _latitude,
          longitude: _longitude,
          accuracyMeters: _accuracyMeters,
          weakGps: _weakGps,
          locationServiceEnabled: _locationServiceEnabled,
          permissionLabel: _locationPermissionLabel,
          onRefresh: () => _refreshLocation(
            requestPermission: false,
            showFeedback: true,
          ),
          onPermissionTap: _resolveLocationAccess,
          activeTracking: true,
          acknowledgedUpdates: _acknowledgedLocationUpdates,
        ),
        const SizedBox(height: 12),
        if (partner != null)
          ReskueSurfaceCard(
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ReskueColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.shield_outlined,
                    color: ReskueColors.success,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        partner.partnerName,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(partner.zoneName, style: context.reskueCaption),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Call response control room',
                  onPressed: _callControlRoom,
                  icon: const Icon(Icons.call_outlined),
                ),
              ],
            ),
          )
        else
          ReskueSurfaceCard(
            child: Row(
              children: <Widget>[
                const Icon(Icons.hourglass_top_rounded, color: ReskueColors.pending),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'A response partner has not been published for this incident yet.',
                    style: context.reskueCaption,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: partner == null
                      ? _showEmergencyNumbersSheet
                      : _callControlRoom,
                  icon: const Icon(Icons.call_outlined),
                  label: Text(
                    partner == null ? 'Call for help' : 'Call control room',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _openFalseAlarmSheet,
                  icon: const Icon(Icons.health_and_safety_outlined),
                  label: const Text("I'm safe"),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    final String accountSubtitle = widget.account.organizationName?.trim().isNotEmpty == true
        ? widget.account.organizationName!
        : widget.account.phoneE164;
    final bool readinessOk = _locationServiceEnabled &&
        _locationAllowed &&
        _dialerAvailable;

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.86,
      backgroundColor: palette.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: ReskueColors.alertMaroon.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: ReskueColors.alertMaroon,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.account.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          accountSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.reskueCaption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ReskueSurfaceCard(
                backgroundColor: _hasLiveProtection
                    ? ReskueColors.success.withValues(alpha: 0.08)
                    : palette.background,
                borderColor: _hasLiveProtection
                    ? ReskueColors.success.withValues(alpha: 0.22)
                    : palette.border,
                child: Row(
                  children: <Widget>[
                    Icon(
                      _hasLiveProtection
                          ? Icons.verified_user_outlined
                          : Icons.shield_outlined,
                      color: _hasLiveProtection
                          ? ReskueColors.success
                          : palette.secondaryText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _hasLiveProtection
                            ? 'Live protection active'
                            : 'Free / test access',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _DrawerAction(
                icon: Icons.fact_check_outlined,
                title: 'Safety readiness',
                subtitle: readinessOk ? 'Device ready' : 'Review device access',
                onTap: () {
                  Navigator.of(context).pop();
                  _showReadinessSheet();
                },
              ),
              _DrawerAction(
                icon: Icons.phone_in_talk_outlined,
                title: 'Emergency numbers',
                subtitle: '10111 · 10177 · 112',
                onTap: () {
                  Navigator.of(context).pop();
                  _showEmergencyNumbersSheet();
                },
              ),
              _DrawerAction(
                icon: widget.isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                title: widget.isDark ? 'Light appearance' : 'Dark appearance',
                subtitle: 'Change the app appearance',
                onTap: widget.onToggleDark,
              ),
              const Spacer(),
              Divider(color: palette.border),
              _DrawerAction(
                icon: Icons.logout_rounded,
                title: 'Sign out',
                subtitle: 'End this app session',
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
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final String message;
  final bool warning;

  const _NoticeCard({required this.message, required this.warning});

  @override
  Widget build(BuildContext context) {
    final Color color = warning ? ReskueColors.pending : ReskueColors.success;
    return ReskueSurfaceCard(
      backgroundColor: color.withValues(alpha: 0.08),
      borderColor: color.withValues(alpha: 0.22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            warning ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: context.reskueCaption)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
          child: Column(
            children: <Widget>[
              Icon(icon, size: 22, color: palette.text),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  const _DrawerAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    final Color color = danger ? ReskueColors.alertMaroon : palette.text;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: color, size: 21),
      title: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: context.reskueCaption),
      trailing: const Icon(Icons.chevron_right_rounded, size: 18),
      onTap: onTap,
    );
  }
}

class _EmergencyNumberTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String number;
  final bool enabled;
  final VoidCallback onCall;

  const _EmergencyNumberTile({
    required this.icon,
    required this.label,
    required this.number,
    required this.enabled,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: ReskueColors.alertMaroon.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: ReskueColors.alertMaroon, size: 20),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(number),
      trailing: IconButton.filledTonal(
        tooltip: 'Call $number',
        onPressed: enabled ? onCall : null,
        icon: const Icon(Icons.call_outlined),
      ),
    );
  }
}
