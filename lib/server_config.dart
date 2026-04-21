import 'package:shared_preferences/shared_preferences.dart';

class ServerConfig {
  static const String _ipKey = 'server_ip';
  static const String _portKey = 'server_port';
  static const String _defaultIP = '192.168.0.18';
  static const int _defaultPort = 5000;

  static Future<String> getServerIP() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ipKey) ?? _defaultIP;
  }

  static Future<int> getServerPort() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_portKey) ?? _defaultPort;
  }

  static Future<String> getServerURL() async {
    final ip = await getServerIP();
    final port = await getServerPort();
    return 'http://$ip:$port';
  }

  static Future<void> setServerIP(String ip) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ipKey, ip);
    print('IP del servidor configurada: $ip');
  }

  static Future<void> setServerPort(int port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_portKey, port);
    print('Puerto del servidor configurado: $port');
  }

  static Future<void> resetToDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_ipKey);
    await prefs.remove(_portKey);
    print('Configuración del servidor reseteada a valores por defecto');
  }
}
