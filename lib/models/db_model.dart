/// Common contract for models persisted by a repository.
abstract interface class DbModel {
  int? get id;
  Map<String, Object?> toMap();
}

DateTime fromMs(Object? v) => DateTime.fromMillisecondsSinceEpoch(v as int);
DateTime? fromMsOrNull(Object? v) => v == null ? null : fromMs(v);
