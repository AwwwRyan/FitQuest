// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';

import 'targets.dart';

part 'profile.freezed.dart';
part 'profile.g.dart';

DateTime _date(String s) {
  final d = DateTime.parse(s);
  return DateTime(d.year, d.month, d.day); // date-only
}

String _dateStr(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

@freezed
abstract class Profile with _$Profile {
  @JsonSerializable(fieldRename: FieldRename.snake)
  const factory Profile({
    required String id,
    required String displayName,
    required Sex sex,
    @JsonKey(fromJson: _date, toJson: _dateStr) required DateTime dateOfBirth,
    required double heightCm,
    required ActivityLevel activityLevel,
    required Goal goal,
    required String timezone,
    // Read only: written by the avatar upload/remove calls, never by a form save (D-086, D-091).
    @JsonKey(includeToJson: false) DateTime? avatarUpdatedAt,
  }) = _Profile;

  factory Profile.fromJson(Map<String, dynamic> json) =>
      _$ProfileFromJson(json);
}
