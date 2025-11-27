import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/course.dart';
import '../../../providers/providers.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/bottom_navigation_dock.dart';
import '../../../widgets/common/common.dart';

import '../../common/common.dart';
import '../create/course_create_page.dart';
import '../course_list_filter.dart';

class TeacherCoursesPage extends ConsumerStatefulWidget {
  const TeacherCoursesPage({
    super.key,
    this.initialFilter = CourseListFilter.all,
  });

  final CourseListFilter initialFilter;

  @override
  ConsumerState<TeacherCoursesPage> createState() => _TeacherCoursesPageState();
}

class _TeacherCoursesPageState extends ConsumerState<TeacherCoursesPage> {
  bool _hasInitialized = false;
  bool _isFetching = false;
  late CourseListFilter _currentFilter;
  bool _inactiveExpanded = false;

  @override
  void initState() {
    super.initState();
    _currentFilter = widget.initialFilter;
    _inactiveExpanded = widget.initialFilter == CourseListFilter.inactive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bottomNavIndexProvider.notifier).state = -1;
      _ensureDataLoaded();
    });
  }

  Future<void> _ensureDataLoaded({bool force = false}) async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null || _isFetching) return;
    if (!force && _hasInitialized) return;

    _isFetching = true;
    try {
      await ref
          .read(courseNotifierProvider.notifier)
          .loadTeacherCourses(user.id);
      _hasInitialized = true;
    } finally {
      if (mounted) {
        setState(() {
          _isFetching = false;
        });
      } else {
        _isFetching = false;
      }
    }
  }

  void _updateFilter(CourseListFilter filter) {
    if (_currentFilter == filter) return;
    setState(() {
      _currentFilter = filter;
      if (filter == CourseListFilter.inactive) {
        _inactiveExpanded = true;
      }
    });
  }

  void _toggleInactiveSection() {
    setState(() {
      _inactiveExpanded = !_inactiveExpanded;
    });
  }

  void _openCreateCourse() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CourseCreatePage()))
        .then((_) => _ensureDataLoaded(force: true));
  }

  @override
  Widget build(BuildContext context) {
    final courseState = ref.watch(courseNotifierProvider);
    final courses = courseState.teacherCourses;

    final active = courses.where((c) => c.isActive).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final inactive = courses.where((c) => !c.isActive).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final isInitialLoading = courseState.isLoading && !_hasInitialized;

    final activeCount = active.length;
    final inactiveCount = inactive.length;
    final totalCount = courses.length;

    final header = HeroHeaderCard(
      onBack: () => Navigator.of(context).maybePop(),
      subtitle: Text(
        'Mi enseñanza',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.7),
            ),
      ),
      title: 'Todos mis cursos',
      description:
          'Filtra, organiza y crea cursos desde una vista consistente con Courseven.',
      pillTiles: [
        InfoPill(
          label: 'Activos',
          value: isInitialLoading ? '—' : activeCount.toString(),
          icon: Icons.play_circle_fill_rounded,
          accentColor: AppTheme.successGreen,
        ),
        InfoPill(
          label: 'Inactivos',
          value: isInitialLoading ? '—' : inactiveCount.toString(),
          icon: Icons.pause_circle_outline_rounded,
          accentColor:
              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
        ),
        InfoPill(
          label: 'Total',
          value: isInitialLoading ? '—' : totalCount.toString(),
          icon: Icons.all_inbox_rounded,
          accentColor: AppTheme.goldAccent,
        ),
      ],
    );

    final children = <Widget>[
      const SizedBox(height: 24),
      if (isInitialLoading) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(
          'Cargando tus cursos…',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ] else
        _buildCoursesContent(
          context: context,
          active: active,
          inactive: inactive,
        ),
      const SizedBox(height: 20),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateCourse,
        backgroundColor: AppTheme.goldAccent,
        foregroundColor: AppTheme.premiumBlack,
        icon: const Icon(Icons.add),
        label: const Text('CREAR CURSO'),
      ),
      bottomNavigationBar: const BottomNavigationDock(indexOverride: -1),
      body: SafeArea(
        child: HeroPageScaffold(
          header: header,
          onRefresh: () => _ensureDataLoaded(force: true),
          children: children,
        ),
      ),
    );
  }

  Widget _buildCoursesContent({
    required BuildContext context,
    required List<Course> active,
    required List<Course> inactive,
  }) {
    final showActive = _currentFilter != CourseListFilter.inactive;
    final showInactive = _currentFilter != CourseListFilter.active;

    final children = <Widget>[
      _buildFilterChips(context),
      if (_currentFilter != CourseListFilter.all) ...[
        const SizedBox(height: 8),
        Text(
          'Mostrando: ${_currentFilter.label.toLowerCase()}',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).hintColor),
        ),
      ],
      const SizedBox(height: 16),
    ];

    if (showActive) {
      children
          .add(_buildSectionHeader(context, 'Cursos activos', active.length));
      if (active.isEmpty) {
        children.add(
          _buildEmptyHint(
            context,
            'Aún no tienes cursos activos. Crea uno nuevo para comenzar.',
          ),
        );
      } else {
        children.addAll(
          active.asMap().entries.map(
            (entry) {
              final i = entry.key;
              final course = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TeacherCourseEntry(
                  position: i + 1,
                  name: course.name,
                  joinCode: course.joinCode,
                  createdAt: course.createdAt,
                  isActive: true,
                ),
              );
            },
          ),
        );
      }
      if (showInactive) {
        children.add(const SizedBox(height: 24));
      }
    }

    if (showInactive) {
      children.add(_buildInactiveSection(context, inactive));
    }

    if (!showActive && !showInactive) {
      children.add(
        _buildEmptyHint(
          context,
          'No hay cursos para mostrar con este filtro.',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: CourseListFilter.values.map((filter) {
        final isSelected = _currentFilter == filter;
        return ChoiceChip(
          label: Text(filter.label),
          selected: isSelected,
          onSelected: (_) => _updateFilter(filter),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: isSelected
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          selectedColor: AppTheme.goldAccent.withValues(alpha: 0.2),
          side: BorderSide(
            color:
                AppTheme.goldAccent.withValues(alpha: isSelected ? 0.6 : 0.3),
          ),
          backgroundColor:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        );
      }).toList(),
    );
  }

  Widget _buildInactiveSection(BuildContext context, List<Course> inactive) {
    final count = inactive.length;
    final subtitle =
        count == 0 ? 'No hay cursos inactivos' : 'Material listo pero detenido';
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _toggleInactiveSection,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: scheme.outline.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _inactiveExpanded ? Icons.expand_less : Icons.expand_more,
                  color: AppTheme.goldAccent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cursos inactivos ($count)',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurface.withValues(alpha: 0.6),
                            ),
                      ),
                    ],
                  ),
                ),
                _CountPill(count: count, color: scheme.primary),
              ],
            ),
          ),
        ),
        if (_inactiveExpanded) ...[
          const SizedBox(height: 16),
          if (inactive.isEmpty)
            _buildEmptyHint(
              context,
              'No hay cursos inactivos actualmente.',
            )
          else
            ...inactive.asMap().entries.map(
              (entry) {
                final i = entry.key;
                final course = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TeacherCourseEntry(
                    position: i + 1,
                    name: course.name,
                    joinCode: course.joinCode,
                    createdAt: course.createdAt,
                    isActive: false,
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, String label, int count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          _CountPill(
              count: count, color: Theme.of(context).colorScheme.primary),
        ],
      ),
    );
  }

  Widget _buildEmptyHint(BuildContext context, String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Text(
        message,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _TeacherCourseEntry extends StatelessWidget {
  final int position;
  final String name;
  final String joinCode;
  final DateTime createdAt;
  final bool isActive;

  const _TeacherCourseEntry({
    required this.position,
    required this.name,
    required this.joinCode,
    required this.createdAt,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppTheme.successGreen : Colors.grey;
    final statusLabel = isActive ? 'Activo' : 'Inactivo';
    final statusIcon = isActive
        ? Icons.play_circle_fill_rounded
        : Icons.pause_circle_outline_rounded;
    final subtitle = 'Código $joinCode • Creado ${_formatDate(createdAt)}';

    return EntryCard(
      position: position,
      title: name,
      subtitle: subtitle,
      trailing: _StatusPill(label: statusLabel, color: color),
      chips: [
        MetaChip(
          icon: statusIcon,
          label: isActive ? 'Curso activo' : 'Curso en pausa',
          color: color,
        ),
        MetaChip(
          icon: Icons.qr_code_rounded,
          label: joinCode,
          color: Theme.of(context).colorScheme.primary,
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final int count;
  final Color? color;

  const _CountPill({required this.count, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillColor = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: pillColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          color: pillColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
