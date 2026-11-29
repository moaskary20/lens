/// Whether the header Support (headset) shortcut is shown.
///
/// Follows the admin `issue_reports` feature flag — updated whenever bootstrap loads.
class SupportShortcut {
  const SupportShortcut._();

  static bool enabled = true;
}
