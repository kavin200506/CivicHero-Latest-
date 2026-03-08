import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class WeatherData {
  final String cityName;
  final String condition;
  final String description;
  final double tempCelsius;
  final double humidity;
  final double windSpeedMs;
  final double? rainLastHour;
  final double? rainLast3Hr;
  final int weatherCode;
  final DateTime fetchedAt;

  bool get isRaining => weatherCode >= 200 && weatherCode < 700;
  bool get isHeavyRain =>
      (rainLastHour ?? 0) >= 7.5 || (rainLast3Hr ?? 0) >= 15.0;
  bool get isFloodRisk =>
      (rainLastHour ?? 0) >= 15.0 || (rainLast3Hr ?? 0) >= 30.0;
  bool get isThunderstorm => weatherCode >= 200 && weatherCode < 300;
  bool get isDrizzle => weatherCode >= 300 && weatherCode < 400;

  WeatherRiskLevel get riskLevel {
    if (isFloodRisk) return WeatherRiskLevel.flood;
    if (isHeavyRain) return WeatherRiskLevel.heavy;
    if (isThunderstorm) return WeatherRiskLevel.storm;
    if (isRaining) return WeatherRiskLevel.rain;
    return WeatherRiskLevel.clear;
  }

  const WeatherData({
    required this.cityName,
    required this.condition,
    required this.description,
    required this.tempCelsius,
    required this.humidity,
    required this.windSpeedMs,
    this.rainLastHour,
    this.rainLast3Hr,
    required this.weatherCode,
    required this.fetchedAt,
  });

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    final weatherList = json['weather'] as List?;
    final main = json['main'] as Map<String, dynamic>? ?? {};
    final wind = json['wind'] as Map<String, dynamic>? ?? {};
    final rain = json['rain'] as Map<String, dynamic>?;

    return WeatherData(
      cityName: json['name'] as String? ?? 'Coimbatore',
      condition: weatherList?.isNotEmpty == true
          ? (weatherList!.first['main'] as String? ?? 'Clear')
          : 'Clear',
      description: weatherList?.isNotEmpty == true
          ? (weatherList!.first['description'] as String? ?? 'clear sky')
          : 'clear sky',
      tempCelsius: (main['temp'] as num?) != null
          ? (main['temp'] as num).toDouble() - 273.15
          : 26.0,
      humidity: (main['humidity'] as num?)?.toDouble() ?? 0,
      windSpeedMs: (wind['speed'] as num?)?.toDouble() ?? 0,
      rainLastHour: rain?['1h'] != null
          ? (rain!['1h'] as num).toDouble()
          : null,
      rainLast3Hr:
          rain?['3h'] != null ? (rain!['3h'] as num).toDouble() : null,
      weatherCode: weatherList?.isNotEmpty == true
          ? (weatherList!.first['id'] as int? ?? 800)
          : 800,
      fetchedAt: DateTime.now(),
    );
  }
}

enum WeatherRiskLevel { clear, rain, heavy, flood, storm }

class WeatherService {
  static WeatherData? _cachedWeather;
  static DateTime? _lastFetch;
  static const _cacheDuration = Duration(minutes: 10);

  static String get _apiKey => dotenv.env['OPENWEATHER_API_KEY'] ?? '';

  static Future<WeatherData?> fetchWeather({
    double lat = 11.0168,
    double lon = 76.9558,
  }) async {
    if (_cachedWeather != null &&
        _lastFetch != null &&
        DateTime.now().difference(_lastFetch!) < _cacheDuration) {
      return _cachedWeather;
    }

    if (_apiKey.isEmpty) return _mockWeatherData();

    try {
      final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather'
        '?lat=$lat&lon=$lon&appid=$_apiKey',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        _cachedWeather = WeatherData.fromJson(data);
        _lastFetch = DateTime.now();
        return _cachedWeather;
      }
    } catch (_) {}

    return _cachedWeather ?? _mockWeatherData();
  }

  static WeatherData _mockWeatherData() {
    return WeatherData(
      cityName: 'Coimbatore',
      condition: 'Rain',
      description: 'moderate rain',
      tempCelsius: 26.5,
      humidity: 82,
      windSpeedMs: 3.2,
      rainLastHour: 5.2,
      rainLast3Hr: 12.0,
      weatherCode: 501,
      fetchedAt: DateTime.now(),
    );
  }

  static double getRiskMultiplier(WeatherData weather, String issueType) {
    if (!weather.isRaining) return 1.0;
    final rainSensitive = <String, double>{
      'Pothole': 1.4,
      'Drainage Overflow': 1.8,
      'Water Leak': 1.6,
      'Road Crack': 1.3,
      'Garbage Pile': 1.2,
      'Streetlight Broken': 1.1,
    };
    final baseMultiplier = rainSensitive[issueType] ?? 1.1;
    if (weather.isFloodRisk) {
      return (baseMultiplier * 1.3).clamp(1.0, 2.5);
    }
    if (weather.isHeavyRain) {
      return (baseMultiplier * 1.15).clamp(1.0, 2.5);
    }
    return baseMultiplier;
  }

  static String getPriorityLabel(WeatherData weather, String issueType) {
    final multiplier = getRiskMultiplier(weather, issueType);
    if (multiplier >= 1.6) return '🌧️ Critical Weather Risk';
    if (multiplier >= 1.3) return '🌦️ Elevated Weather Risk';
    if (multiplier >= 1.1) return '🌂 Weather Risk';
    return '';
  }
}
