import 'package:material_ui/material_ui.dart';
import 'package:json_annotation/json_annotation.dart';

import '../database/database.dart';

class DateTimeConverter extends JsonConverter<DateTime, String> {
  const DateTimeConverter();

  @override
  DateTime fromJson(String json) => DateTime.parse(json);

  @override
  String toJson(DateTime object) => object.toIso8601String();
}

class NullableColorConverter extends JsonConverter<Color?, int?> {
  const NullableColorConverter();

  @override
  Color? fromJson(int? json) => json != null ? Color(json) : null;

  @override
  int? toJson(Color? object) => object?.toARGB32();
}

class PoemModelConverter extends JsonConverter<List<PoemModel>, List?> {
  const PoemModelConverter();

  @override
  List<PoemModel> fromJson(List? json) {
    if (json == null) return [];
    return json.map((e) {
      if (e is Map<String, dynamic>) {
        final map = Map<String, dynamic>.from(e);
        if (map['createdAt'] == null && map['lastEdit'] != null) {
          map['createdAt'] = map['lastEdit'];
        }
        map['serverVersion'] = 0;
        map['isDirty'] = true;
        map['isHardDeleted'] ??= false;
        return PoemModel.fromJson(map);
      }
      return PoemModel.fromJson(e);
    }).toList();
  }

  @override
  List toJson(List<PoemModel> object) {
    return object.map((e) => e.toJson()).toList();
  }
}
