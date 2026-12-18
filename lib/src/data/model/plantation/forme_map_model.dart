import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import 'package:agro_employee_public/src/core/utils/plantation_status.dart';

/// bool / "true" / 1 — бэкенд отдаёт флаги по-разному; нет поля — false.
bool _parseBool(dynamic v) =>
    v == true || v == 1 || (v is String && v.toLowerCase() == 'true');

/// Сосед на карте рисования (из `nearby/map`, см. CreateMapPageVm).
class FormeMapPlantation {
  final int id;
  final List<FormeMapCoordinate> coordinates;
  final bool isChecked;
  final bool isRejected;
  final double? totalArea;
  final String? farmerName;
  final List<String> konturNumber;

  FormeMapPlantation({
    required this.id,
    required this.coordinates,
    required this.isChecked,
    this.isRejected = false,
    this.totalArea,
    this.farmerName,
    required this.konturNumber,
  });

  factory FormeMapPlantation.fromJson(Map<String, dynamic> json) =>
      FormeMapPlantation(
        id: json["id"] ?? 0,
        coordinates: json["coordinates"] == null
            ? []
            : List<FormeMapCoordinate>.from(
                json["coordinates"].map((x) => FormeMapCoordinate.fromJson(x))),
        isChecked: json["is_checked"] ?? false,
        isRejected: _parseBool(json["is_rejected"]),
        totalArea: json["total_area"]?.toDouble(),
        farmerName: json["farmer_name"],
        konturNumber: json["kontur_number"] == null
            ? []
            : List<String>.from(json["kontur_number"]),
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "coordinates": List<dynamic>.from(coordinates.map((x) => x.toJson())),
        "is_checked": isChecked,
        "is_rejected": isRejected,
        "total_area": totalArea,
        "farmer_name": farmerName,
        "kontur_number": konturNumber,
      };

  (String, AppStatus) get status =>
      plantationStatus(isRejected: isRejected, isChecked: isChecked);
}

class FormeMapCoordinate {
  final double latitude;
  final double longitude;

  FormeMapCoordinate({
    required this.latitude,
    required this.longitude,
  });

  factory FormeMapCoordinate.fromJson(Map<String, dynamic> json) =>
      FormeMapCoordinate(
        latitude: (json["latitude"] ?? 0.0).toDouble(),
        longitude: (json["longitude"] ?? 0.0).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        "latitude": latitude,
        "longitude": longitude,
      };
}
