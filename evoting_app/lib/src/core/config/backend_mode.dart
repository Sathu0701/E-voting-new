/// Backend mode switch.
///
/// Default is Supabase mode for real device usage.
///
/// To force demo mode:
/// `flutter run --dart-define=DEMO_MODE=true`
const bool kDemoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: false);
