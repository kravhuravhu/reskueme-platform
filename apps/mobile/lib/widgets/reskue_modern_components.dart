import 'package:flutter/material.dart';

import '../design/reskue_design.dart';
import '../theme/reskue_theme.dart';

class ReskueSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  const ReskueSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ReskueSpacing.md),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    final Widget card = AnimatedContainer(
      duration: ReskueMotion.fast,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.surface,
        borderRadius: BorderRadius.circular(ReskueRadius.card),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: Theme.of(context).brightness == Brightness.light
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0A111827),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: child,
    );

    if (onTap == null) {
      return card;
    }

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(ReskueRadius.card),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class ReskueStatusChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final bool solid;

  const ReskueStatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.solid = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color foreground = solid ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: solid ? color : color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: solid ? color : color.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 11.5,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class ReskueHeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const ReskueHeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: palette.text),
          ),
        ),
      ),
    );
  }
}

class ReskueLocationCard extends StatelessWidget {
  final double? latitude;
  final double? longitude;
  final double? accuracyMeters;
  final bool weakGps;
  final bool locationServiceEnabled;
  final String permissionLabel;
  final VoidCallback onRefresh;
  final VoidCallback onPermissionTap;
  final bool activeTracking;
  final int acknowledgedUpdates;

  const ReskueLocationCard({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.weakGps,
    required this.locationServiceEnabled,
    required this.permissionLabel,
    required this.onRefresh,
    required this.onPermissionTap,
    this.activeTracking = false,
    this.acknowledgedUpdates = 0,
  });

  bool get _hasLocation => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    final String coordinateText = _hasLocation
        ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
        : 'No location fix available';
    final String accuracyText = accuracyMeters == null
        ? 'Accuracy unavailable'
        : 'Accuracy ±${accuracyMeters!.round()} m';

    return ReskueSurfaceCard(
      backgroundColor: palette.surfaceRaised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (_hasLocation ? ReskueColors.success : ReskueColors.pending)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _hasLocation ? Icons.my_location_rounded : Icons.location_searching_rounded,
                  color: _hasLocation ? ReskueColors.success : ReskueColors.pending,
                ),
              ),
              const SizedBox(width: ReskueSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Current location', style: context.reskueTitleMedium),
                    const SizedBox(height: 3),
                    Text(
                      activeTracking
                          ? 'Live tracking is active for this incident'
                          : 'Used only when you activate an emergency',
                      style: context.reskueCaption,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh location',
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: ReskueSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(ReskueSpacing.sm),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  coordinateText,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _hasLocation ? accuracyText : 'Tap refresh or review location access',
                  style: context.reskueCaption,
                ),
              ],
            ),
          ),
          const SizedBox(height: ReskueSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ReskueStatusChip(
                label: locationServiceEnabled ? 'Location on' : 'Location off',
                icon: locationServiceEnabled ? Icons.location_on_outlined : Icons.location_off_outlined,
                color: locationServiceEnabled ? ReskueColors.success : ReskueColors.pending,
              ),
              ReskueStatusChip(
                label: permissionLabel,
                icon: Icons.admin_panel_settings_outlined,
                color: permissionLabel == 'Allowed'
                    ? ReskueColors.success
                    : ReskueColors.pending,
              ),
              if (weakGps)
                const ReskueStatusChip(
                  label: 'Weak GPS',
                  icon: Icons.gps_not_fixed_rounded,
                  color: ReskueColors.pending,
                ),
              if (activeTracking)
                ReskueStatusChip(
                  label: '$acknowledgedUpdates updates acknowledged',
                  icon: Icons.sync_rounded,
                  color: ReskueColors.success,
                ),
            ],
          ),
          if (!locationServiceEnabled || permissionLabel != 'Allowed') ...<Widget>[
            const SizedBox(height: ReskueSpacing.sm),
            TextButton.icon(
              onPressed: onPermissionTap,
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('Review location access'),
            ),
          ],
        ],
      ),
    );
  }
}

class ReskueReadinessRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String status;
  final Color statusColor;
  final VoidCallback? onTap;

  const ReskueReadinessRow({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.statusColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Icon(icon, size: 19, color: palette.text),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(description, style: context.reskueCaption),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ReskueStatusChip(label: status, color: statusColor),
          ],
        ),
      ),
    );
  }
}

class ReskueIncidentTimeline extends StatelessWidget {
  final String status;

  const ReskueIncidentTimeline({super.key, required this.status});

  int get _activeIndex {
    switch (status) {
      case 'PENDING_VERIFICATION':
        return 1;
      case 'DISPATCH_CONFIRMED':
      case 'ESCALATED_NO_RESPONSE':
        return 2;
      case 'PARTNER_ASSIGNED':
        return 3;
      case 'UNIT_EN_ROUTE':
        return 4;
      case 'UNIT_ON_SCENE':
        return 5;
      case 'RESOLVED':
      case 'FALSE_ALARM':
        return 5;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReskuePalette palette = context.reskuePalette;
    const List<String> labels = <String>[
      'Sent',
      'Verify',
      'Dispatch',
      'Assigned',
      'En route',
      'On scene',
    ];
    final int active = _activeIndex;

    return Column(
      children: <Widget>[
        Row(
          children: List<Widget>.generate(labels.length * 2 - 1, (int index) {
            if (index.isOdd) {
              final int step = index ~/ 2;
              final bool complete = step < active;
              return Expanded(
                child: AnimatedContainer(
                  duration: ReskueMotion.normal,
                  height: 2,
                  color: complete ? ReskueColors.success : palette.borderStrong,
                ),
              );
            }
            final int step = index ~/ 2;
            final bool complete = step < active;
            final bool current = step == active;
            final Color color = complete
                ? ReskueColors.success
                : current
                    ? reskueStatusColor(status)
                    : palette.borderStrong;
            return AnimatedContainer(
              duration: ReskueMotion.normal,
              width: current ? 24 : 18,
              height: current ? 24 : 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: complete || current ? color : palette.surface,
                border: Border.all(color: color, width: 2),
              ),
              child: complete
                  ? const Icon(Icons.check_rounded, size: 12, color: Colors.white)
                  : null,
            );
          }),
        ),
        const SizedBox(height: 8),
        Row(
          children: labels
              .map(
                (String label) => Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.secondaryText,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
