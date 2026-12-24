import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../design_system/tokens/colors.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';

enum _GpsProblem { serviceOff, denied, deniedForever }

/// Постоянная плашка сверху, пока в телефоне выключен GPS или у приложения
/// нет разрешения на геолокацию. Для экранов, где без GPS работать нельзя
/// (создание, правка на месте, «Рядом», задача). Нажатие открывает то, что
/// нужно включить.
class GpsRequiredBanner extends StatefulWidget {
  const GpsRequiredBanner({super.key, required this.child});

  final Widget child;

  @override
  State<GpsRequiredBanner> createState() => _GpsRequiredBannerState();
}

class _GpsRequiredBannerState extends State<GpsRequiredBanner>
    with WidgetsBindingObserver {
  _GpsProblem? _problem;
  StreamSubscription<ServiceStatus>? _serviceSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
    // GPS включают/выключают из шторки, не уходя с экрана.
    try {
      _serviceSub = Geolocator.getServiceStatusStream().listen((_) => _check());
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Разрешение меняют в настройках телефона — перепроверяем по возврату.
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _serviceSub?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    _GpsProblem? problem;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        problem = _GpsProblem.serviceOff;
      } else {
        final permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.deniedForever) {
          problem = _GpsProblem.deniedForever;
        } else if (permission == LocationPermission.denied) {
          problem = _GpsProblem.denied;
        }
      }
    } catch (_) {
      // Плашка не важнее экрана: не смогли проверить — не показываем.
    }
    if (mounted && problem != _problem) setState(() => _problem = problem);
  }

  Future<void> _fix() async {
    try {
      switch (_problem) {
        case _GpsProblem.serviceOff:
          await Geolocator.openLocationSettings();
        case _GpsProblem.denied:
          await Geolocator.requestPermission();
        case _GpsProblem.deniedForever:
          await Geolocator.openAppSettings();
        case null:
          return;
      }
    } catch (_) {}
    await _check();
  }

  String get _text => switch (_problem) {
        _GpsProblem.serviceOff => "GPS öçirilgan. Yoqiş uçun bosing",
        _GpsProblem.denied => "Joylaşuvga ruxsat yöq. Ruxsat beriş uçun bosing",
        _ => "Joylaşuvga ruxsat yöq. Sozlamalarda ruxsat bering",
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_problem != null)
          Material(
            color: AppColors.warning,
            child: InkWell(
              onTap: _fix,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_off_rounded,
                        color: AppColors.white, size: 20),
                    const SizedBox(width: AppSpacing.ms),
                    Expanded(
                      child: Text(
                        _text,
                        style: AppTypography.secondary(context)
                            .copyWith(color: AppColors.white),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.white, size: 20),
                  ],
                ),
              ),
            ),
          ),
        Expanded(child: widget.child),
      ],
    );
  }
}
