class ServicioServidor {
  static const String urlNube = 'https://yamerotruena.westus2.cloudapp.azure.com';

  static const String urlBase =
      String.fromEnvironment('SERVIDOR', defaultValue: urlNube);

  static String get urlAnalizar => '$urlBase/analizar-audio';
}
