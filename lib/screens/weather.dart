import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'app_pallete.dart';

/// أيقونة طقس مؤتة براس الصفحة (البيانات من Open-Meteo، بدون مفتاح API)
class WeatherBadge extends StatefulWidget {
  const WeatherBadge({super.key});

  @override
  State<WeatherBadge> createState() => _WeatherBadgeState();
}

class _WeatherBadgeState extends State<WeatherBadge> {
  // إحداثيات تقريبية لمؤتة (عدّلها إذا بدك أدق)
  static const double _lat = 31.09;
  static const double _lon = 35.70;

  Timer? _timer;
  double? _temp;
  double _wind = 0;
  int _code = 0;
  bool _isDay = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(minutes: 15), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$_lat',
      'longitude': '$_lon',
      'current': 'temperature_2m,weather_code,wind_speed_10m,is_day',
      'timezone': 'auto',
    });

    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final current =
          (jsonDecode(res.body) as Map<String, dynamic>)['current'] as Map;
      if (!mounted) return;
      setState(() {
        _temp = (current['temperature_2m'] as num).toDouble();
        _wind = (current['wind_speed_10m'] as num).toDouble();
        _code = (current['weather_code'] as num).toInt();
        _isDay = current['is_day'] == 1;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// رموز الطقس (WMO) → وصف وأيقونة
  (String, IconData) get _info {
    if (_code == 0) {
      return ('صافي', _isDay ? Icons.wb_sunny_rounded : Icons.nightlight_round);
    }
    if (_code <= 3) return ('غائم جزئياً أو كلياً', Icons.cloud_rounded);
    if (_code <= 48) return ('ضباب', Icons.foggy);
    if (_code <= 67) return ('ماطر', Icons.water_drop_rounded);
    if (_code <= 77) return ('ثلج', Icons.ac_unit_rounded);
    if (_code <= 82) return ('زخات مطر', Icons.water_drop_rounded);
    if (_code <= 86) return ('زخات ثلج', Icons.ac_unit_rounded);
    return ('عواصف رعدية', Icons.thunderstorm_rounded);
  }

  /// بيعرض التفاصيل، وإذا فشل التحميل بيعيد المحاولة
  Future<void> _onTap() async {
    if (_temp == null || _failed) await _load();
    if (!mounted) return;
    final temp = _temp;
    final text = temp == null
        ? 'تعذّر تحميل الطقس'
        : '${_info.$1} • ${temp.round()}° • الرياح ${_wind.round()} كم/س'
            '${_failed ? ' (آخر قراءة)' : ''} • Open-Meteo';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPal.of(context);
    final temp = _temp;

    return Tooltip(
      message: 'طقس مؤتة',
      child: Material(
        color: p.surface,
        shape: StadiumBorder(side: BorderSide(color: p.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: _onTap,
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  temp == null ? Icons.cloud_queue_rounded : _info.$2,
                  color: p.title,
                  size: 20,
                ),
                const SizedBox(width: 4),
                Text(
                  temp == null ? '--°' : '${temp.round()}°',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: p.title,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
} 
