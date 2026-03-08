import 'package:flutter/material.dart';
import '../services/weather_service.dart';

class WeatherRiskBadge extends StatelessWidget {
  final WeatherData weather;
  final String issueType;

  const WeatherRiskBadge({
    super.key,
    required this.weather,
    required this.issueType,
  });

  @override
  Widget build(BuildContext context) {
    final label = WeatherService.getPriorityLabel(weather, issueType);
    if (label.isEmpty || !weather.isRaining) return const SizedBox.shrink();

    final color = weather.isFloodRisk
        ? const Color(0xFF880E4F)
        : weather.isHeavyRain
            ? const Color(0xFFE53935)
            : const Color(0xFF1565C0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class WeatherInfoCard extends StatelessWidget {
  final WeatherData weather;

  const WeatherInfoCard({super.key, required this.weather});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _gradientColors(),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_weatherEmoji(), style: const TextStyle(fontSize: 36)),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${weather.tempCelsius.toStringAsFixed(1)}°C',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    weather.description.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '💧 ${weather.humidity.toInt()}%',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Text(
                    '💨 ${weather.windSpeedMs.toStringAsFixed(1)} m/s',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  if (weather.rainLastHour != null)
                    Text(
                      '🌧️ ${weather.rainLastHour!.toStringAsFixed(1)} mm/hr',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (weather.isRaining) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _riskMessage(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            _roadImpactText(),
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ],
      ),
    );
  }

  List<Color> _gradientColors() {
    if (weather.isFloodRisk) return [const Color(0xFF1A237E), const Color(0xFF283593)];
    if (weather.isHeavyRain) return [const Color(0xFF1565C0), const Color(0xFF1976D2)];
    if (weather.isRaining) return [const Color(0xFF0277BD), const Color(0xFF0288D1)];
    return [const Color(0xFF1976D2), const Color(0xFF0097A7)];
  }

  String _weatherEmoji() {
    if (weather.isFloodRisk) return '🌊';
    if (weather.isThunderstorm) return '⛈️';
    if (weather.isHeavyRain) return '🌧️';
    if (weather.isDrizzle) return '🌦️';
    if (weather.isRaining) return '🌧️';
    return '☀️';
  }

  String _riskMessage() {
    if (weather.isFloodRisk) {
      return 'FLOOD RISK — Drainage and waterlogging hazards are critically urgent now.';
    }
    if (weather.isHeavyRain) {
      return 'Heavy rain — Potholes and drainage issues are dangerous. Priority repairs needed.';
    }
    return 'Active rainfall — Road hazards worsening. Check map for elevated risk areas.';
  }

  String _roadImpactText() {
    if (!weather.isRaining) {
      return 'Dry conditions — Normal road hazard severity.';
    }
    return 'Rain severity multiplier active — AI scores adjusted for current weather conditions.';
  }
}
