class AppConfig {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://api.reskueme.nkscapital.co.za',
  );

  static const wsUrl = String.fromEnvironment(
    'WS_URL',
    defaultValue: 'ws://api.reskueme.nkscapital.co.za/ws',
  );

  // Seeded test user UUIDs
  static const unsubscribedB2cUserId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  static const subscribedB2cUserId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
}
