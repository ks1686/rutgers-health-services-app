/// Compile-time flags for the Help Now screen.
///
/// [liveCalls] turns the helpline rows into real `tel:` / `sms:` launches.
/// It defaults to **on** for v1. `tel:` on Android resolves to ACTION_DIAL,
/// which fills the number and waits for the person to press call, so the app
/// never places a call by itself. iOS shows its own confirm prompt for `tel:`.
/// The app holds no CALL_PHONE permission and must not request one.
///
/// [crisisCalls] covers only 911 and 988 (call and text), on Help Now and on
/// the start-up disclaimer. In-person test sessions build with
/// `CRISIS_CALLS=false` so a stray tap in the room cannot open the dialer to
/// 911 or 988. The buttons stay on screen so testers can still react to them.
///
/// [showUnconfirmedRows] reveals the peer warmline and Community Wellness
/// Center rows. They stay **off** until CSPNJ confirms the numbers and hours;
/// the numbers currently in the catalog are placeholders and must not be
/// dialed. See AGENTS.md section 7.
class HelpNowConfig {
  const HelpNowConfig({
    this.liveCalls = true,
    this.crisisCalls = true,
    this.showUnconfirmedRows = false,
  });

  /// Whether tapping a helpline row opens the phone's own dialer.
  final bool liveCalls;

  /// Whether the 911 and 988 buttons open the dialer or messages.
  final bool crisisCalls;

  /// Whether to show rows whose phone numbers are not yet confirmed by CSPNJ.
  final bool showUnconfirmedRows;

  /// Whether a button may open the dialer or messages. [crisisLine] is true
  /// for 911 and 988.
  bool canLaunch({required bool crisisLine}) =>
      liveCalls && (crisisCalls || !crisisLine);

  static HelpNowConfig fromEnvironment() {
    return const HelpNowConfig(
      liveCalls: bool.fromEnvironment('HELP_NOW_LIVE', defaultValue: true),
      crisisCalls: bool.fromEnvironment('CRISIS_CALLS', defaultValue: true),
      showUnconfirmedRows: bool.fromEnvironment(
        'HELP_NOW_UNCONFIRMED',
        defaultValue: false,
      ),
    );
  }
}
