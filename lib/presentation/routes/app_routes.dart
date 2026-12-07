// lib/presentation/routes/app_routes.dart

import 'package:flutter/material.dart';
import 'package:calisthenics_app/domain/models/exercise.dart';
import 'package:calisthenics_app/domain/models/custom_program.dart';
import 'package:calisthenics_app/presentation/screens/exercise_detail_screen.dart';
import 'package:calisthenics_app/presentation/screens/user_profile_screen.dart';
import 'package:calisthenics_app/presentation/screens/athlete_profile_screen.dart';
import 'package:calisthenics_app/presentation/screens/streak_details_screen.dart';
import 'package:calisthenics_app/presentation/screens/weekly_goal_screen.dart';
import 'package:calisthenics_app/presentation/screens/total_time_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_session_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_summary_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_library_screen.dart';
import 'package:calisthenics_app/presentation/screens/stats_screen.dart';
import 'package:calisthenics_app/presentation/screens/custom_plan_screen.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_detail_screen.dart';
import 'package:calisthenics_app/presentation/screens/custom_program_day_session_screen.dart';
import 'package:calisthenics_app/presentation/screens/main_swipe_shell.dart';
import 'package:calisthenics_app/presentation/screens/program_day_editor_screen.dart';
import 'package:calisthenics_app/presentation/screens/program_manage_screen.dart';
import 'package:calisthenics_app/presentation/screens/workout_history_screen.dart';
import 'package:calisthenics_app/presentation/screens/analytics_screen.dart';
import 'package:calisthenics_app/presentation/screens/coach_chat_screen.dart';

class AppRoutes {
  static const String home = '/';
  static const String detail = '/detail';
  static const String userProfile = '/profile';
  static const String workoutSession = '/workout';
  static const String workoutSummary = '/workout-summary';
  static const String workoutLibrary = '/workout-library';
  static const String stats = '/stats';
  static const String customPlan = '/custom-plan';
  static const String customProgramDetail = '/custom-program-detail';
  static const String customProgramDaySession = '/custom-program/day-session';
  static const String programDayEditor = '/custom-program/day-editor';
  static const String programManage = '/custom-program/manage';
  static const String athleteProfile = '/profile/athlete';
  static const String streakDetails = '/profile/streak';
  static const String weeklyGoal = '/profile/weekly-goal';
  static const String totalTime = '/profile/total-time';
  static const String workoutHistory = '/profile/workout-history';
  static const String analytics = '/profile/analytics';
  static const String coachChat = '/coach';

  static const List<String> _tabOrder = [
    home,
    workoutLibrary,
    stats,
    userProfile,
  ];

  static String? _lastRouteName;

  static PageRouteBuilder _buildSlideRoute({
    required Widget page,
    required RouteSettings settings,
  }) {
    final currentName = settings.name;
    final fromIndex = _tabOrder.indexOf(_lastRouteName ?? '');
    final toIndex = _tabOrder.indexOf(currentName ?? '');

    Offset begin = const Offset(1.0, 0.0);
    if (fromIndex >= 0 && toIndex >= 0 && fromIndex != toIndex) {
      begin = toIndex > fromIndex
          ? const Offset(1.0, 0.0)
          : const Offset(-1.0, 0.0);
    }

    _lastRouteName = currentName;

    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

        return SlideTransition(
          position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curve),
          child: child,
        );
      },
    );
  }

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return _buildSlideRoute(
          page: const MainSwipeShell(),
          settings: settings,
        );
      case userProfile:
        return _buildSlideRoute(
          page: const UserProfileScreen(),
          settings: settings,
        );
      case detail:
        final exercise = settings.arguments;
        if (exercise is! Exercise) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: ExerciseDetailScreen(exercise: exercise),
          settings: settings,
        );
      case workoutSession:
        final exercise = settings.arguments;
        if (exercise is! Exercise) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: WorkoutSessionScreen(exercise: exercise),
          settings: settings,
        );
      case workoutSummary:
        final args = settings.arguments;
        if (args is! WorkoutSummaryArgs) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: WorkoutSummaryScreen(args: args),
          settings: settings,
        );
      case workoutLibrary:
        return _buildSlideRoute(
          page: const WorkoutLibraryScreen(),
          settings: settings,
        );
      case stats:
        return _buildSlideRoute(
          page: const StatsScreen(),
          settings: settings,
        );
      case customPlan:
        return _buildSlideRoute(
          page: const CustomPlanScreen(),
          settings: settings,
        );
      case customProgramDetail:
        final program = settings.arguments;
        if (program is! CustomProgram) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: CustomProgramDetailScreen(program: program),
          settings: settings,
        );
      case customProgramDaySession:
        final args = settings.arguments;
        if (args is! CustomProgramDaySessionArgs) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: CustomProgramDaySessionScreen(args: args),
          settings: settings,
        );
      case programDayEditor:
        final args = settings.arguments;
        if (args is! ProgramDayEditorArgs) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: ProgramDayEditorScreen(args: args),
          settings: settings,
        );
      case programManage:
        final programId = settings.arguments;
        if (programId is! String) {
          return _buildInvalidArgsRoute(settings);
        }
        return _buildSlideRoute(
          page: ProgramManageScreen(programId: programId),
          settings: settings,
        );
      case athleteProfile:
        return _buildSlideRoute(
          page: const AthleteProfileScreen(),
          settings: settings,
        );
      case streakDetails:
        return _buildSlideRoute(
          page: const StreakDetailsScreen(),
          settings: settings,
        );
      case weeklyGoal:
        return _buildSlideRoute(
          page: const WeeklyGoalScreen(),
          settings: settings,
        );
      case totalTime:
        return _buildSlideRoute(
          page: const TotalTimeScreen(),
          settings: settings,
        );
      case workoutHistory:
        return _buildSlideRoute(
          page: const WorkoutHistoryScreen(),
          settings: settings,
        );
      case analytics:
        return _buildSlideRoute(
          page: const AnalyticsScreen(),
          settings: settings,
        );
      case coachChat:
        return _buildSlideRoute(
          page: const CoachChatScreen(),
          settings: settings,
        );
      default:
        return _buildSlideRoute(
          page: Scaffold(
            body: Center(
              child: Text('No route defined for ${settings.name}'),
            ),
          ),
          settings: settings,
        );
    }
  }

  static Route<dynamic> _buildInvalidArgsRoute(RouteSettings settings) {
    return _buildSlideRoute(
      page: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 40.0,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(height: 12.0),
                  Text(
                    'Sayfa parametreleri eksik veya geçersiz (${settings.name}).',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16.0),
                  Builder(
                    builder: (context) => FilledButton(
                      onPressed: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            home,
                            (route) => false,
                          );
                        }
                      },
                      child: const Text('Geri Dön'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      settings: settings,
    );
  }
}
