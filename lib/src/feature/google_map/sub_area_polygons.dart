import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../data/model/plantation/edit_plantation.dart';
import '../../data/model/plantation/new_plantation_model.dart' show Coordinate;
import 'map_colors.dart';

/// Нарисованные участки плантации (GA-32) поверх её контура: фруктовые
/// зоны, открытая и непригодная земля, каждый вид своим цветом.
Set<Polygon> subAreaPolygons(EditPlantationModel m) {
  Polygon poly(String id, List<Coordinate> points, Color color) => Polygon(
        polygonId: PolygonId(id),
        points: [
          for (final c in points)
            if (c.latitude != null && c.longitude != null)
              LatLng(c.latitude!, c.longitude!),
        ],
        strokeColor: color,
        strokeWidth: 2,
        fillColor: color.withValues(alpha: 0.35),
        zIndex: 2,
      );

  final zones = m.fruitAreas ?? const <FruitArea>[];
  return {
    for (var i = 0; i < zones.length; i++)
      if ((zones[i].coordinates?.length ?? 0) >= 3)
        poly('sub_fruit_$i', zones[i].coordinates!, MapColors.subFruit),
    for (var i = 0; i < m.emptyAreaPolygons.length; i++)
      poly('sub_empty_$i', m.emptyAreaPolygons[i], MapColors.subEmpty),
    for (var i = 0; i < m.notUsableAreaPolygons.length; i++)
      poly('sub_not_usable_$i', m.notUsableAreaPolygons[i],
          MapColors.subNotUsable),
  };
}
