import 'package:flutter/foundation.dart';

/// A user-defined label an ayah can be filed under, e.g. "tijabo".
///
/// A tag is identified by its [name] rather than its [id]: the picker sheet
/// creates one optimistically, before the database has assigned an id, and
/// equality by name (case-insensitively, matching the table's own `COLLATE
/// NOCASE` unique index) is what lets that optimistic row and its stored twin
/// compare equal once the write lands.
@immutable
class Tag {
  /// Row id, assigned by the database. Null before the tag is stored.
  final int? id;

  final String name;

  /// When the tag was first created. List order is alphabetical by [name],
  /// not by this — it exists for parity with the rest of the schema and for
  /// a future "newest tags first" view.
  final DateTime createdAt;

  const Tag({required this.name, required this.createdAt, this.id});

  Tag copyWith({int? id, String? name, DateTime? createdAt}) {
    return Tag(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Tag && other.name.toLowerCase() == name.toLowerCase();

  @override
  int get hashCode => name.toLowerCase().hashCode;

  @override
  String toString() => 'Tag(id: $id, name: $name)';
}
