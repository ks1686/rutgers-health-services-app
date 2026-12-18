import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../links/phone_links.dart';
import '../../theme/cwc_theme.dart';
import '../../widgets/link_launcher.dart';
import '../my_health/data/emergency_card.dart';
import '../my_health/visible_health.dart';
import 'calling_off_dialog.dart';
import 'help_now_actions.dart';
import 'help_now_config.dart';

const helpNowEmergencyCardPref = 'cwc_help_now_show_emergency_card';

class HelpNowScreen extends StatefulWidget {
  const HelpNowScreen({super.key, this.config, this.launcher});

  final HelpNowConfig? config;
  final LinkLauncher? launcher;

  @override
  State<HelpNowScreen> createState() => _HelpNowScreenState();
}

class _HelpNowScreenState extends State<HelpNowScreen> {
  bool _showEmergencyCard = false;
  bool _cardPrefReady = false;

  HelpNowConfig get _config => widget.config ?? HelpNowConfig.fromEnvironment();

  @override
  void initState() {
    super.initState();
    _loadCardPref();
  }

  /// The card choice is a nice-to-have. If storage fails it starts off and
  /// the helplines below still work.
  Future<void> _loadCardPref() async {
    var show = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      show = prefs.getBool(helpNowEmergencyCardPref) ?? false;
    } catch (_) {
      show = false;
    }
    if (!mounted) return;
    setState(() {
      _showEmergencyCard = show;
      _cardPrefReady = true;
    });
  }

  Future<void> _setShowCard(bool value) async {
    setState(() => _showEmergencyCard = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(helpNowEmergencyCardPref, value);
    } catch (_) {
      // Kept for this visit only.
    }
  }

  Future<void> _open(Uri uri) async {
    final launcher = widget.launcher ?? _launchExternal;
    var opened = false;
    try {
      opened = await launcher(uri);
    } catch (e) {
      // M2. No dialer or messaging app (a tablet, a locked-down phone)
      // throws instead of returning false. Never leave the person stuck.
      if (kDebugMode) debugPrint('Help Now could not open $uri: $e');
    }
    if (opened || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => _DialItYourselfDialog(uri: uri),
    );
  }

  Future<bool> _launchExternal(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Opens the phone's own dialer with the number filled in. On Android a
  /// `tel:` URI is ACTION_DIAL: nothing is placed until the person presses
  /// call, which is why the app needs no CALL_PHONE permission.
  void _onAction(HelpNowAction action) {
    if (!_config.canLaunch(crisisLine: action.crisisLine)) {
      showCallingOffDialog(context, crisisLine: action.crisisLine);
      return;
    }
    final uri = action.callUri ?? action.textUri;
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('That number is not available yet.'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    _open(uri);
  }

  @override
  Widget build(BuildContext context) {
    final actions = helpNowActions(
      showUnconfirmedRows: _config.showUnconfirmedRows,
    );
    final emergency = [
      for (final action in actions)
        if (action.section == HelpNowSection.emergency) action,
    ];
    final additional = [
      for (final action in actions)
        if (action.section == HelpNowSection.additional) action,
    ];
    final visible = VisibleHealth.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help Now'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Text(
            "You're not alone",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            !_config.liveCalls
                ? 'One tap to reach support. Calling is turned off in this '
                      'build.'
                : !_config.crisisCalls
                ? 'This is a test version. The 911 and 988 buttons do not '
                      'open your phone. The other lines open the number, '
                      'filled in, and you place the call yourself.'
                : 'One tap opens the phone number, filled in. You place the '
                      'call yourself. This app never dials for you.',
            style: const TextStyle(
              color: CwcColors.sub,
              height: 1.4,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          if (_cardPrefReady)
            _EmergencyCardBlock(
              showCard: _showEmergencyCard,
              onChanged: _setShowCard,
              detailsHidden: visible.hidden,
              preview: emergencyCardPreview(visible.snapshot),
            ),
          const SizedBox(height: 20),
          const _SectionLabel('Emergency'),
          const SizedBox(height: 8),
          for (final action in emergency) ...[
            _HelpActionButton(
              action: action,
              onPressed: () => _onAction(action),
              opensPhone: _config.canLaunch(crisisLine: action.crisisLine),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          const _SectionLabel('Additional support'),
          const SizedBox(height: 8),
          for (final action in additional) ...[
            _HelpActionButton(
              action: action,
              onPressed: () => _onAction(action),
              opensPhone: _config.canLaunch(crisisLine: action.crisisLine),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 12),
          const Text(
            'Works even without internet',
            textAlign: TextAlign.center,
            style: TextStyle(color: CwcColors.sub, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: CwcColors.ink,
      ),
    );
  }
}

class _EmergencyCardBlock extends StatelessWidget {
  const _EmergencyCardBlock({
    required this.showCard,
    required this.onChanged,
    required this.preview,
    this.detailsHidden = false,
  });

  final bool showCard;
  final ValueChanged<bool> onChanged;
  final String preview;
  final bool detailsHidden;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 48,
          title: const Text(
            'Show my emergency card here',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            showCard
                ? 'Only what you chose in My Health is visible on this unlocked screen.'
                : 'Off by default. Nothing from My Health shows until you choose it.',
            style: const TextStyle(
              color: CwcColors.sub,
              fontSize: 18,
              height: 1.35,
            ),
          ),
          value: showCard,
          activeThumbColor: CwcColors.primary,
          onChanged: onChanged,
        ),
        if (showCard)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CwcColors.primaryTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: CwcColors.line),
            ),
            child: Text(
              detailsHidden ? kHelperHiddenHint : preview,
              style: const TextStyle(height: 1.4, fontSize: 18),
            ),
          ),
      ],
    );
  }
}

/// Spoken name for a Help Now row. Visible text stays the same.
String helpNowSemanticsLabel(HelpNowAction action, {bool opensPhone = true}) {
  if (!opensPhone && (action.callUri != null || action.textUri != null)) {
    return '${action.label}. Calling is off in this test app.';
  }
  if (action.label == '911 Emergency') {
    return 'Call 911, emergency. Opens your phone dialer.';
  }
  if (action.textUri != null && action.callUri == null) {
    return '${action.label}. Opens your phone messages.';
  }
  if (action.callUri != null) {
    final spoken = action.label.startsWith('Call ')
        ? action.label
        : 'Call ${action.label}';
    return '$spoken. Opens your phone dialer.';
  }
  return '${action.label}. This number is not available yet.';
}

class _HelpActionButton extends StatelessWidget {
  const _HelpActionButton({
    required this.action,
    required this.onPressed,
    this.opensPhone = true,
  });

  final HelpNowAction action;
  final VoidCallback onPressed;
  final bool opensPhone;

  @override
  Widget build(BuildContext context) {
    final isEmergency = action.style == HelpNowStyle.emergencyFilled;
    final child = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Text(
            action.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isEmergency ? 22 : 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            action.detail,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w400,
              height: 1.3,
              color: _detailColor(action.style),
            ),
          ),
        ],
      ),
    );

    final Widget button;
    switch (action.style) {
      case HelpNowStyle.emergencyFilled:
        button = FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: CwcColors.neutralEmphasis,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          child: child,
        );
      case HelpNowStyle.primaryFilled:
        button = FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: child,
        );
      case HelpNowStyle.blackOutline:
        button = OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: CwcColors.neutralEmphasis,
            side: const BorderSide(
              color: CwcColors.neutralEmphasis,
              width: 1.5,
            ),
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: child,
        );
      case HelpNowStyle.neutralOutline:
        button = OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: child,
        );
    }
    return Semantics(
      button: true,
      label: helpNowSemanticsLabel(action, opensPhone: opensPhone),
      excludeSemantics: true,
      child: button,
    );
  }

  Color _detailColor(HelpNowStyle style) {
    switch (style) {
      case HelpNowStyle.emergencyFilled:
      case HelpNowStyle.primaryFilled:
        return Colors.white;
      case HelpNowStyle.blackOutline:
      case HelpNowStyle.neutralOutline:
        return CwcColors.sub;
    }
  }
}

/// Shown when the phone would not open its dialer or messages app.
class _DialItYourselfDialog extends StatelessWidget {
  const _DialItYourselfDialog({required this.uri});

  final Uri uri;

  @override
  Widget build(BuildContext context) {
    final isText = uri.scheme == 'sms';
    final number = phoneForDisplay(uri.path);
    return AlertDialog(
      title: Text(isText ? 'Text this number' : 'Dial this number'),
      // Scrolls so the number and the steps stay reachable on a small
      // phone at the largest text size.
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            number,
            key: const ValueKey('help-now-number'),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: CwcColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isText
                ? 'This phone could not open messages. Text $number from '
                      'another phone or app.'
                : 'This phone could not open the dialer. Dial $number from '
                      'any phone.',
            style: const TextStyle(fontSize: 18, height: 1.4),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: phoneDialable(number)));
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Copy number'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
