import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef UnsavedChangesGuard = Future<bool> Function(String? intentDescription);

final unsavedChangesGuardProvider =
    StateProvider<UnsavedChangesGuard?>((ref) => null);
