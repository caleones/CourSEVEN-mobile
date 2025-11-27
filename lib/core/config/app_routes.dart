import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../presentation/pages/auth/login_page.dart';
import '../../presentation/pages/home/home_page.dart';
import '../../presentation/pages/course/course_detail_page.dart';

class AppRoutes {
  static const String login = '/login';
  static const String emailVerification = '/email-verification';
  static const String home = '/home';
  static const String courseCreate = '/course-create';
  static const String categoryCreate = '/category-create';
  static const String groupCreate = '/group-create';
  static const String joinCourse = '/join-course';
  static const String allCourses = '/all-courses';
  static const String courseDetail = '/course-detail';
  static const String courseCategories = '/course-categories';
  static const String courseGroups = '/course-groups';
  static const String categoryGroups = '/category-groups';
  static const String courseActivities = '/course-activities';
  static const String activityCreate = '/activity-create';
  static const String courseEdit = '/course-edit';
  static const String activityDetail = '/activity-detail';
  static const String activityEdit = '/activity-edit';
  static const String categoryDetail = '/category-detail';
  static const String categoryEdit = '/category-edit';
  static const String groupDetail = '/group-detail';
  static const String groupEdit = '/group-edit';
  static const String courseStudents = '/course-students';
  static const String studentDetail = '/student-detail';
  static const String categoryActivities = '/category-activities';
  static const String peerReviewList = '/peer-review-list';
  static const String peerReviewEvaluate = '/peer-review-evaluate';
  static const String peerReviewGroupSummary = '/peer-review-group-summary';
  static const String peerReviewCourseSummary = '/peer-review-course-summary';

  static const String activityPeerReviewResults =
      '/activity-peer-review-results';
  static const String groupPeerReviewResults = '/group-peer-review-results';
  static const String studentPeerReviewResults = '/student-peer-review-results';
  static const String assessmentDetail = '/assessment-detail';
  static const String studentPeerReviewOwnResults =
      '/student-peer-review-own-results';
  static const String studentCoursePeerResults = '/student-course-peer-results';

  static const List<String> _legacyRoutesOrder = [
    emailVerification,
    courseCreate,
    categoryCreate,
    groupCreate,
    joinCourse,
    allCourses,
    courseCategories,
    courseGroups,
    categoryGroups,
    courseActivities,
    activityCreate,
    courseEdit,
    activityDetail,
    activityEdit,
    categoryDetail,
    categoryEdit,
    groupDetail,
    groupEdit,
    courseStudents,
    studentDetail,
    categoryActivities,
    peerReviewList,
    peerReviewEvaluate,
    peerReviewGroupSummary,
    peerReviewCourseSummary,
    activityPeerReviewResults,
    groupPeerReviewResults,
    studentPeerReviewResults,
    assessmentDetail,
    studentPeerReviewOwnResults,
    studentCoursePeerResults,
  ];

  static const Set<String> _legacyBlockedRoutes = {
    ..._legacyRoutesOrder,
  };

  static Widget Function() _guardedPage(
    String routeName,
    Widget Function() builder,
  ) {
    return () {
      if (_legacyBlockedRoutes.contains(routeName)) {
        return Scaffold(
          appBar: AppBar(title: const Text('Ruta no disponible')),
          body: Center(
            child: Text('La ruta "$routeName" no está disponible.'),
          ),
        );
      }
      return builder();
    };
  }

  static List<GetPage> routes = [
    GetPage(name: login, page: _guardedPage(login, () => const LoginPage())),
    GetPage(name: home, page: _guardedPage(home, () => const HomePage())),
    GetPage(
        name: courseDetail,
        page: _guardedPage(
          courseDetail,
          () {
            final args = Get.arguments as Map? ?? {};
            return CourseDetailPage(
              courseId: args['courseId']?.toString() ?? '',
              isTeacherView: args['isTeacherView'] == true,
            );
          },
        )),
    ..._legacyRoutesOrder.map(
      (route) => GetPage(
        name: route,
        page: _guardedPage(route, () => const SizedBox.shrink()),
      ),
    ),
  ];
}
