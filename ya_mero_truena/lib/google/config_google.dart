const String googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue:
      '854990707745-m6on1jhi5eiug2haea4n85d0rq9jtrq1.apps.googleusercontent.com',
);

bool get googleConfigurado => googleWebClientId.isNotEmpty;
