enum CourseListFilter { all, active, inactive }

extension CourseListFilterX on CourseListFilter {
  String get label {
    switch (this) {
      case CourseListFilter.all:
        return 'Todos';
      case CourseListFilter.active:
        return 'Activos';
      case CourseListFilter.inactive:
        return 'Inactivos';
    }
  }

  bool matches(bool isActive) {
    switch (this) {
      case CourseListFilter.all:
        return true;
      case CourseListFilter.active:
        return isActive;
      case CourseListFilter.inactive:
        return !isActive;
    }
  }
}
