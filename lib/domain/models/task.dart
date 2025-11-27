import 'package:meta/meta.dart';

class TaskType {
  static const String individual = 'individual';
  static const String group = 'group';

  static bool isValid(String value) => value == individual || value == group;
}

@immutable
class Task {
  final String id;
  final String learningSpaceId;
  final String title;
  final String? description;
  final int position;

  final String type;
  final double weight;
  final DateTime? dueDate;

  final double teacherRatio;
  final double peerRatio;

  final String createdBy;
  final DateTime createdAt;
  final bool isActive;

  const Task({
    required this.id,
    required this.learningSpaceId,
    required this.title,
    this.description,
    this.position = 0,
    required this.type,
    required this.weight,
    this.dueDate,
    required this.teacherRatio,
    required this.peerRatio,
    required this.createdBy,
    required this.createdAt,
    this.isActive = true,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['_id'] as String,
      learningSpaceId: json['learning_space_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      position: _parseInt(json['position']),
      type: json['type'] as String,
      weight: _parseDouble(json['weight']),
      dueDate: json['due_date'] == null || (json['due_date'] as String).isEmpty
          ? null
          : DateTime.parse(json['due_date'] as String),
      teacherRatio: _parseDouble(json['teacher_ratio']),
      peerRatio: _parseDouble(json['peer_ratio']),
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'learning_space_id': learningSpaceId,
      'title': title,
      'description': description,
      'position': position,
      'type': type,
      'weight': weight,
      'due_date': dueDate?.toIso8601String(),
      'teacher_ratio': teacherRatio,
      'peer_ratio': peerRatio,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  bool get hasDueDate => dueDate != null;
  bool get isOverdue => hasDueDate && DateTime.now().isAfter(dueDate!);
  bool get isExpired => isOverdue;
  bool get isGroupTask => type == TaskType.group;
  bool get requiresPeerReview => peerRatio > 0;
  double get teacherWeight => teacherRatio / 100;
  double get peerWeight => peerRatio / 100;
  double get totalRatio => teacherRatio + peerRatio;

  bool get ratiosAreBalanced => (totalRatio - 100).abs() < 0.01;

  Duration? timeUntilDue({DateTime? reference}) {
    if (!hasDueDate) return null;
    final now = reference ?? DateTime.now();
    return dueDate!.difference(now);
  }

  Task copyWith({
    String? id,
    String? learningSpaceId,
    String? title,
    String? description,
    int? position,
    String? type,
    double? weight,
    DateTime? dueDate,
    double? teacherRatio,
    double? peerRatio,
    String? createdBy,
    DateTime? createdAt,
    bool? isActive,
  }) {
    final newType = type ?? this.type;
    assert(TaskType.isValid(newType), 'Tipo de tarea inválido');

    return Task(
      id: id ?? this.id,
      learningSpaceId: learningSpaceId ?? this.learningSpaceId,
      title: title ?? this.title,
      description: description ?? this.description,
      position: position ?? this.position,
      type: newType,
      weight: weight ?? this.weight,
      dueDate: dueDate ?? this.dueDate,
      teacherRatio: teacherRatio ?? this.teacherRatio,
      peerRatio: peerRatio ?? this.peerRatio,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() {
    return 'Task{id: $id, learningSpaceId: $learningSpaceId, title: $title, position: $position, type: $type, weight: $weight, dueDate: $dueDate, teacherRatio: $teacherRatio, peerRatio: $peerRatio, createdBy: $createdBy, createdAt: $createdAt, isActive: $isActive}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Task &&
        other.id == id &&
        other.learningSpaceId == learningSpaceId &&
        other.title == title &&
        other.description == description &&
        other.position == position &&
        other.type == type &&
        other.weight == weight &&
        other.dueDate == dueDate &&
        other.teacherRatio == teacherRatio &&
        other.peerRatio == peerRatio &&
        other.createdBy == createdBy &&
        other.createdAt == createdAt &&
        other.isActive == isActive;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        learningSpaceId.hashCode ^
        title.hashCode ^
        (description?.hashCode ?? 0) ^
        position.hashCode ^
        type.hashCode ^
        weight.hashCode ^
        (dueDate?.hashCode ?? 0) ^
        teacherRatio.hashCode ^
        peerRatio.hashCode ^
        createdBy.hashCode ^
        createdAt.hashCode ^
        isActive.hashCode;
  }
}

int _parseInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

double _parseDouble(dynamic value) {
  if (value == null) return 0;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value) ?? 0;
  }
  return 0;
}
