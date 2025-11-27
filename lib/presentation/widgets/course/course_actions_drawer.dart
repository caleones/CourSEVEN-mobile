import 'package:flutter/material.dart';
import '../common/common.dart';

class CourseActionsDrawer extends StatelessWidget {
  final bool isTeacherView;
  final VoidCallback onClose;
  final VoidCallback? onEditCourse;
  final VoidCallback? onViewStudents;
  final VoidCallback? onCreateLearningSpace;
  final VoidCallback? onOrganizeSpaces;
  final VoidCallback? onAssignWeights;
  final bool organizeEnabled;
  final bool isOrganizing;
  final bool assignWeightsEnabled;
  final bool isAssigningWeights;
  final bool isCourseActive;
  final bool isLifecycleBusy;
  final VoidCallback? onToggleCourseStatus;
  final VoidCallback? onDeleteCourse;
  // Callback to view submissions (grading hub) for the course. Visible only to teachers.
  final VoidCallback? onViewSubmissions;
  // Callback to view peer reviews for the course. Visible only to teachers.
  final VoidCallback? onViewPeerReviews;

  const CourseActionsDrawer({
    super.key,
    required this.isTeacherView,
    required this.onClose,
    this.onEditCourse,
    this.onViewStudents,
    this.onCreateLearningSpace,
    this.onOrganizeSpaces,
    this.onAssignWeights,
    this.organizeEnabled = true,
    this.isOrganizing = false,
    this.assignWeightsEnabled = true,
    this.isAssigningWeights = false,
    this.isCourseActive = true,
    this.isLifecycleBusy = false,
    this.onToggleCourseStatus,
    this.onDeleteCourse,
    this.onViewSubmissions,
    this.onViewPeerReviews,
  });

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions(context);

    return AppActionsDrawer(
      headerIcon: Icons.dashboard_customize_rounded,
      description: isTeacherView
          ? 'Accede a herramientas avanzadas para administrar tu curso.'
          : 'Opciones rápidas para tu rol como estudiante.',
      onClose: onClose,
      actions: actions,
    );
  }

  List<AppDrawerAction> _buildActions(BuildContext context) {
    final actions = <AppDrawerAction>[];

    if (isTeacherView) {
      actions.addAll([
        AppDrawerAction(
          icon: Icons.create_new_folder_rounded,
          title: 'Crear espacio de aprendizaje',
          onTap: onCreateLearningSpace,
          enabled: onCreateLearningSpace != null,
        ),
        AppDrawerAction(
          icon: Icons.edit_rounded,
          title: 'Editar curso',
          onTap: onEditCourse,
          enabled: onEditCourse != null,
        ),
        AppDrawerAction(
          icon: Icons.people_alt_rounded,
          title: 'Ver estudiantes',
          onTap: onViewStudents,
          enabled: onViewStudents != null,
        ),
        AppDrawerAction(
          icon: Icons.view_week_rounded,
          title: isOrganizing
              ? 'Organizando espacios…'
              : 'Organizar espacios de aprendizaje',
          onTap: onOrganizeSpaces,
          enabled: organizeEnabled && onOrganizeSpaces != null,
        ),
        AppDrawerAction(
          icon: Icons.scale_rounded,
          title: isAssigningWeights
              ? 'Asignando ponderaciones…'
              : 'Asignar ponderaciones',
          onTap: onAssignWeights,
          enabled: assignWeightsEnabled && onAssignWeights != null,
        ),
        AppDrawerAction(
          icon: isCourseActive ? Icons.pause_circle : Icons.play_circle,
          title: isCourseActive ? 'Pausar curso' : 'Reactivar curso',
          onTap: onToggleCourseStatus,
          enabled: !isLifecycleBusy && onToggleCourseStatus != null,
        ),
        AppDrawerAction(
          icon: Icons.fact_check_rounded,
          title: 'Calificar tareas',
          onTap: onViewSubmissions,
          enabled: onViewSubmissions != null,
        ),
        AppDrawerAction(
          icon: Icons.rate_review_rounded,
          title: 'Ver coevaluaciones',
          onTap: onViewPeerReviews,
          enabled: onViewPeerReviews != null,
        ),
      ]);
    } else {
      if (onViewStudents != null) {
        actions.add(
          AppDrawerAction(
            icon: Icons.people_alt_rounded,
            title: 'Ver mis compañeros',
            onTap: onViewStudents,
          ),
        );
      }
    }

    return actions;
  }
}
