class Coordinate {
  final double? latitude;
  final double? longitude;

  Coordinate({
    this.latitude,
    this.longitude,
  });

  factory Coordinate.fromJson(Map<String, dynamic> json) => Coordinate(
        latitude: json["latitude"]?.toDouble(),
        longitude: json["longitude"]?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
      };
}

class Investment {
  final String? investType;
  final double? investmentAmount;

  Investment({
    this.investType,
    this.investmentAmount,
  });

  Map<String, dynamic> toJson() => {
        'invest_type': investType,
        'investment_amount': investmentAmount,
      };
}

class Trellis {
  final int? trellisType;
  final int? trellisCount;
  final double? trellisInstalledArea;

  Trellis({
    this.trellisType,
    this.trellisCount,
    this.trellisInstalledArea,
  });

  Map<String, dynamic> toJson() => {
        'trellis_type': trellisType,
        'trellis_count': trellisCount,
        'trellis_installed_area': trellisInstalledArea,
      };
}

class Subsidy {
  final String? year;
  final String? contractNumber;
  final int? direction;
  final double? amount;
  final bool? efficiency;

  Subsidy({
    this.year,
    this.contractNumber,
    this.direction,
    this.amount,
    this.efficiency,
  });

  Map<String, dynamic> toJson() => {
        'year': year,
        'contract_number': contractNumber,
        'direction': direction,
        'amount': amount,
        'efficiency': efficiency,
      };
}

class Reservoir {
  final String? reservoirType;
  // Бэк принимает дробный объём (1.5 м³).
  final num? reservoirVolume;

  Reservoir({
    this.reservoirType,
    this.reservoirVolume,
  });

  Map<String, dynamic> toJson() => {
        'reservoir_type': reservoirType,
        'reservoir_volume': reservoirVolume,
      };
}

/// Поля мевали майдона, общие для create ([FruitArea] здесь) и edit
/// (`edit_plantation.dart`): по ним шторка мевы заполняется для правки.
/// [plantedYear] в create — строка, в edit — число.
abstract interface class FruitAreaFields {
  int? get fruit;
  int? get variety;
  int? get rootstock;
  String? get fruitName;
  String? get varietyName;
  String? get rootstockName;
  Object? get plantedYear;
  String? get plantedDate;
  double? get area;
  String? get schema;
  double? get weight;
  bool? get fenced;
  bool? get iqtisodiysamarasiz;
  double? get economicInefficientArea;
  List<Coordinate>? get coordinates;
}

class FruitArea implements FruitAreaFields {
  @override
  final int? fruit; // ID фрукта
  @override
  final int? variety; // ID сорта
  @override
  final int? rootstock; // ID подвоя
  @override
  final String? fruitName; // Название фрукта
  @override
  final String? varietyName; // Название сорта
  @override
  final String? rootstockName; // Название подвоя
  @override
  final String? plantedYear;
  @override
  final String? plantedDate; // YYYY-MM-DD; год бэк берёт из даты
  @override
  final double? area;
  @override
  final String? schema;
  @override
  final double? weight;
  @override
  final bool? fenced;
  @override
  final bool? iqtisodiysamarasiz;
  @override
  final double? economicInefficientArea;

  /// Нарисованная зона (GA-32), только для обычной посадки.
  @override
  final List<Coordinate>? coordinates;

  FruitArea({
    this.fruit,
    this.variety,
    this.rootstock,
    this.fruitName,
    this.varietyName,
    this.rootstockName,
    this.plantedYear,
    this.plantedDate,
    this.area,
    this.schema,
    this.weight,
    this.fenced,
    this.iqtisodiysamarasiz,
    this.economicInefficientArea,
    this.coordinates,
  });

  Map<String, dynamic> toJson() => {
        'fruit': fruit,
        'variety': variety,
        'rootstock': rootstock,
        'planted_year': plantedYear,
        'planted_date': plantedDate,
        'area': area,
        'schema': schema,
        'weight': weight,
        'fenced': fenced,
        'iqtisodiy_samarasiz': iqtisodiysamarasiz,
        'economic_inefficient_area': economicInefficientArea ?? 0.0,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is FruitArea &&
        other.fruit == fruit &&
        other.variety == variety &&
        other.rootstock == rootstock &&
        other.plantedYear == plantedYear &&
        other.plantedDate == plantedDate &&
        other.area == area &&
        other.schema == schema &&
        other.weight == weight &&
        other.fenced == fenced &&
        other.iqtisodiysamarasiz == iqtisodiysamarasiz &&
        other.economicInefficientArea == economicInefficientArea;
  }

  @override
  int get hashCode {
    return fruit.hashCode ^
        variety.hashCode ^
        rootstock.hashCode ^
        plantedYear.hashCode ^
        plantedDate.hashCode ^
        area.hashCode ^
        schema.hashCode ^
        weight.hashCode ^
        fenced.hashCode ^
        iqtisodiysamarasiz.hashCode ^
        economicInefficientArea.hashCode;
  }
}

class Types {
  final int? plantationType;
  final int? typeChoice;
  final int? subtype;

  Types({
    this.plantationType,
    this.typeChoice,
    this.subtype,
  });

  Map<String, dynamic> toJson() => {
        'plantation_type': plantationType,
        'type_choice': typeChoice,
        'subtype': subtype,
      };
}

class Garden {
  final String? gardenEstablishedYear;
  final String? district;
  final String? farmer;
  final String? emptyArea;
  final String? irrigationArea;
  final String? fertilityScore;
  final String? landType;
  final String? notUsableArea;
  final String? irrigationSystemsCount;
  final bool? isFertile;
  final Types? types;
  final List<Coordinate>? coordinates;
  final List<Investment>? investments;
  final List<Trellis>? trellises;
  final List<Subsidy>? subsidies;
  final List<Reservoir>? reservoirs;
  final List<FruitArea>? fruitAreas;
  final String? dealNumber;
  final String? dealDate;
  final String? resolutionNumber;
  final String? resolutionDate;

  /// Нарисованные открытая и непригодная земля (GA-32); бэку — список из одного.
  final List<Coordinate>? emptyAreaPolygon;
  final List<Coordinate>? notUsableAreaPolygon;

  Garden({
    this.gardenEstablishedYear,
    this.district,
    this.farmer,
    this.emptyArea,
    this.irrigationArea,
    this.fertilityScore,
    this.landType,
    this.notUsableArea,
    this.irrigationSystemsCount,
    this.isFertile,
    this.types,
    this.coordinates,
    this.investments,
    this.trellises,
    this.subsidies,
    this.reservoirs,
    this.fruitAreas,
    this.dealNumber,
    this.dealDate,
    this.resolutionNumber,
    this.resolutionDate,
    this.emptyAreaPolygon,
    this.notUsableAreaPolygon,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = {
      'garden_established_year': gardenEstablishedYear,
      'district': district,
      'farmer': farmer,
      'empty_area': emptyArea,
      'irrigation_area': irrigationArea,
      'fertility_score': fertilityScore,
      'land_type': landType,
      'not_usable_area': notUsableArea,
      'irrigation_systems_count': irrigationSystemsCount,
      'is_fertile': isFertile,
      if (dealNumber != null && dealNumber!.isNotEmpty)
        'deal_number': dealNumber,
      if (dealDate != null && dealDate!.isNotEmpty) 'deal_date': dealDate,
      if (resolutionNumber != null && resolutionNumber!.isNotEmpty)
        'resolution_number': resolutionNumber,
      if (resolutionDate != null && resolutionDate!.isNotEmpty)
        'resolution_date': resolutionDate,
    };
    if (types != null) {
      json['types[plantation_type]'] = types!.plantationType;
      json['types[type_choice]'] = types!.typeChoice;
      json['types[subtype]'] = types!.subtype;
    }

    if (coordinates != null) {
      for (int i = 0; i < coordinates!.length; i++) {
        json['coordinates[$i][latitude]'] = coordinates![i].latitude.toString();
        json['coordinates[$i][longitude]'] =
            coordinates![i].longitude.toString();
      }
    }

    if (investments != null) {
      for (int i = 0; i < investments!.length; i++) {
        json['investments[$i][invest_type]'] = investments![i].investType;
        json['investments[$i][investment_amount]'] =
            investments![i].investmentAmount.toString();
      }
    }

    if (trellises != null) {
      for (int i = 0; i < trellises!.length; i++) {
        json['trellises[$i][trellis_type]'] = trellises![i].trellisType;
        json['trellises[$i][trellis_count]'] = trellises![i].trellisCount;
        json['trellises[$i][trellis_installed_area]'] =
            trellises![i].trellisInstalledArea.toString();
      }
    }

    if (subsidies != null) {
      for (int i = 0; i < subsidies!.length; i++) {
        json['subsidies[$i][year]'] = subsidies![i].year;
        json['subsidies[$i][contract_number]'] = subsidies![i].contractNumber;
        json['subsidies[$i][direction]'] = subsidies![i].direction;
        json['subsidies[$i][amount]'] = subsidies![i].amount.toString();
        json['subsidies[$i][efficiency]'] = subsidies![i].efficiency.toString();
      }
    }

    if (reservoirs != null) {
      for (int i = 0; i < reservoirs!.length; i++) {
        json['reservoirs[$i][reservoir_type]'] = reservoirs![i].reservoirType;
        final v = reservoirs![i].reservoirVolume;
        // 2.0 → "2", 1.5 → "1.5"
        json['reservoirs[$i][reservoir_volume]'] =
            v is double && v == v.truncateToDouble()
                ? v.toInt().toString()
                : v.toString();
      }
    }

    if (fruitAreas != null) {
      for (int i = 0; i < fruitAreas!.length; i++) {
        final fa = fruitAreas![i];

        // Базовые поля для обоих режимов
        json['fruit_areas[$i][fruit]'] = fa.fruit;
        json['fruit_areas[$i][variety]'] = fa.variety;
        json['fruit_areas[$i][iqtisodiy_samarasiz]'] =
            fa.iqtisodiysamarasiz ?? false;

        // rootstock опционален для обоих режимов
        if (fa.rootstock != null) {
          json['fruit_areas[$i][rootstock]'] = fa.rootstock;
        }

        if (fa.iqtisodiysamarasiz == true) {
          // Экономически неэффективная площадь
          json['fruit_areas[$i][economic_inefficient_area]'] =
              fa.economicInefficientArea ?? 0.0;
          // planted_year, area, schema, weight, fenced автоматически устанавливаются бэкендом
        } else {
          // Обычная посадка
          json['fruit_areas[$i][planted_year]'] = fa.plantedYear;
          if (fa.plantedDate != null) {
            json['fruit_areas[$i][planted_date]'] = fa.plantedDate;
          }
          json['fruit_areas[$i][area]'] = fa.area?.toString() ?? '0';

          // Опциональные поля
          if (fa.schema != null) json['fruit_areas[$i][schema]'] = fa.schema;
          if (fa.weight != null) {
            json['fruit_areas[$i][weight]'] = fa.weight.toString();
          }
          if (fa.fenced != null) json['fruit_areas[$i][fenced]'] = fa.fenced;
          final zone = fa.coordinates;
          if (zone != null) {
            for (var j = 0; j < zone.length; j++) {
              json['fruit_areas[$i][coordinates][$j][latitude]'] =
                  zone[j].latitude.toString();
              json['fruit_areas[$i][coordinates][$j][longitude]'] =
                  zone[j].longitude.toString();
            }
          }
        }
      }
    }

    void polygon(String key, List<Coordinate>? points) {
      if (points == null) return;
      for (var j = 0; j < points.length; j++) {
        json['$key[0][$j][latitude]'] = points[j].latitude.toString();
        json['$key[0][$j][longitude]'] = points[j].longitude.toString();
      }
    }

    polygon('empty_area_polygons', emptyAreaPolygon);
    polygon('not_usable_area_polygons', notUsableAreaPolygon);

    return json;
  }
}
