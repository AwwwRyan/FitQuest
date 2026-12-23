// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Profile _$ProfileFromJson(Map<String, dynamic> json) => _Profile(
  id: json['id'] as String,
  displayName: json['display_name'] as String,
  sex: $enumDecode(_$SexEnumMap, json['sex']),
  dateOfBirth: _date(json['date_of_birth'] as String),
  heightCm: (json['height_cm'] as num).toDouble(),
  activityLevel: $enumDecode(_$ActivityLevelEnumMap, json['activity_level']),
  goal: $enumDecode(_$GoalEnumMap, json['goal']),
  timezone: json['timezone'] as String,
  avatarUpdatedAt: json['avatar_updated_at'] == null
      ? null
      : DateTime.parse(json['avatar_updated_at'] as String),
);

Map<String, dynamic> _$ProfileToJson(_Profile instance) => <String, dynamic>{
  'id': instance.id,
  'display_name': instance.displayName,
  'sex': _$SexEnumMap[instance.sex]!,
  'date_of_birth': _dateStr(instance.dateOfBirth),
  'height_cm': instance.heightCm,
  'activity_level': _$ActivityLevelEnumMap[instance.activityLevel]!,
  'goal': _$GoalEnumMap[instance.goal]!,
  'timezone': instance.timezone,
};

const _$SexEnumMap = {Sex.male: 'male', Sex.female: 'female'};

const _$ActivityLevelEnumMap = {
  ActivityLevel.sedentary: 'sedentary',
  ActivityLevel.light: 'light',
  ActivityLevel.moderate: 'moderate',
  ActivityLevel.active: 'active',
  ActivityLevel.veryActive: 'very_active',
};

const _$GoalEnumMap = {
  Goal.lose: 'lose',
  Goal.maintain: 'maintain',
  Goal.gain: 'gain',
};
