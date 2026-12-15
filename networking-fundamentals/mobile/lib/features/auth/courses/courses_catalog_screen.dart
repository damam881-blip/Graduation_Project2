import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:networking_fundamentals/l10n/app_localizations.dart';

import '../../../main.dart';
import '../../content/data/content_repository.dart';
import '../../content/domain/content_models.dart';
import '../register_screen.dart';
import 'course_detail_screen.dart';

class CoursesCatalogScreen extends StatefulWidget {
  const CoursesCatalogScreen({super.key, this.repository, this.signedIn});

  final ContentRepository? repository;
  final bool? signedIn;

  @override
  State<CoursesCatalogScreen> createState() => _CoursesCatalogScreenState();
}

class _CoursesCatalogScreenState extends State<CoursesCatalogScreen> {
  late final ContentRepository _repository;

  late Future<_CatalogView> _catalog;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ContentRepository();
    _catalog = _load();
  }

  Future<_CatalogView> _load() async {
    final catalog = await _repository.fetchCatalog();
    final unlocked = <String, bool>{};

    for (final course in catalog.items) {
      unlocked[course.courseId] = await _repository.isCourseUnlocked(
        course.courseId,
      );
    }

    return _CatalogView(catalog: catalog, unlocked: unlocked);
  }

  void _reload() {
    setState(() {
      _catalog = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isArabic = languageCode == 'ar';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.account_tree_outlined,
                          color: Color(0xFF0284C7),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.guestMode,
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.grey,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            l10n.exploreTheFoundations,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () => MyApp.of(context).changeLanguage(
                      isArabic ? const Locale('en') : const Locale('ar'),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF1E293B)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      isArabic ? 'EN' : 'العربية',
                      style: const TextStyle(
                        color: Color(0xFF0284C7),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        l10n.guestAccess,
                        style: const TextStyle(
                          fontSize: 9,
                          color: Color(0xFF0284C7),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.previewTodayLearningPathLife,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.upgradeToFreeAccount,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const RegisterScreen(),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          l10n.createFreeAccount,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Text(
                l10n.sixStepsStrongerFoundation,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),

              Expanded(
                child: FutureBuilder<_CatalogView>(
                  future: _catalog,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0284C7),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return _buildError(context, snapshot.error);
                    }

                    final view = snapshot.data;

                    if (view == null || view.catalog.items.isEmpty) {
                      return Center(
                        child: Text(
                          l10n.noCoursesPublished,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      );
                    }

                    return _buildCourseList(context, view);
                  },
                ),
              ),
            ],
          ),
        ),
      ),

      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          border: Border(top: BorderSide(color: Color(0xFF1E293B))),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(Icons.menu_book, l10n.navLearn, true),
            _buildNavItem(Icons.grid_view_outlined, l10n.navTools, false),
            _buildNavItem(Icons.psychology_outlined, l10n.navAiTutor, false),
            _buildNavItem(Icons.person_outline, l10n.navProfile, false),
          ],
        ),
      ),
    );
  }

  Widget _buildCourseList(BuildContext context, _CatalogView view) {
    final l10n = AppLocalizations.of(context)!;
    final total = view.catalog.items.length;
    final languageCode = Localizations.localeOf(context).languageCode;
    final signedIn =
        widget.signedIn ?? FirebaseAuth.instance.currentUser != null;

    return ListView.builder(
      itemCount: total,
      itemBuilder: (context, index) {
        final course = view.catalog.items[index];
        final isOpen = view.unlocked[course.courseId] ?? false;
        final number =
            '${course.order.toString().padLeft(2, '0')} / '
            '${total.toString().padLeft(2, '0')}';
        final details = l10n.lessonsAndMinutes(
          course.lessonCount,
          course.estimatedMinutes,
        );
        final badge = isOpen ? l10n.openBadge : l10n.lockedBadge;
        final statusText = isOpen
            ? l10n.openNow
            : signedIn
            ? l10n.finishPreviousToUnlock
            : l10n.createAccountToUnlock;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B)
                .withValues(alpha: isOpen ? 0.5 : 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isOpen
                  ? const Color(0xFF0284C7).withValues(alpha: 0.4)
                  : const Color(0xFF1E293B),
            ),
          ),
          child: InkWell(
            key: ValueKey('course-card-${course.courseId}'),
            onTap: isOpen
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CourseDetailScreen(
                          course: course,
                          repository: _repository,
                        ),
                      ),
                    );
                  }
                : () => _showLockedCourseMessage(context, isGuest: !signedIn),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isOpen
                                ? Icons.account_tree_outlined
                                : Icons.lock_outline,
                            color: isOpen
                                ? const Color(0xFF0284C7)
                                : Colors.grey,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            number,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isOpen
                              ? const Color(0xFF0284C7).withValues(alpha: 0.2)
                              : Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 10,
                            color: isOpen
                                ? const Color(0xFF0284C7)
                                : Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    course.title.resolve(languageCode),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isOpen ? Colors.white : Colors.grey[300],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    details,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        isOpen ? Icons.play_circle_outline : Icons.lock_outline,
                        size: 13,
                        color: isOpen ? const Color(0xFF0284C7) : Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          statusText,
                          style: TextStyle(
                            fontSize: 10,
                            color: isOpen
                                ? const Color(0xFF0284C7)
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showLockedCourseMessage(BuildContext context, {required bool isGuest}) {
    final l10n = AppLocalizations.of(context)!;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(
          l10n.accessRestricted,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          isGuest ? l10n.createAccountToUnlock : l10n.finishPreviousToUnlock,
          style: const TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          if (isGuest)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegisterScreen(),
                  ),
                );
              },
              child: Text(l10n.createFreeAccount),
            ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, Object? error) {
    final l10n = AppLocalizations.of(context)!;
    final failure = error is ContentFailure ? error : null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              failure?.isOffline ?? false
                  ? Icons.cloud_off_outlined
                  : Icons.error_outline,
              color: Colors.grey,
              size: 28,
            ),
            const SizedBox(height: 10),
            Text(
              (failure?.isOffline ?? false)
                  ? l10n.offlineNoContent
                  : l10n.contentUnavailable,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _reload,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF0284C7)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.retry,
                style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isSelected) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          color: isSelected ? const Color(0xFF0284C7) : Colors.grey,
          size: 20,
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: isSelected ? const Color(0xFF0284C7) : Colors.grey,
          ),
        ),
      ],
    );
  }
}

class _CatalogView {
  const _CatalogView({required this.catalog, required this.unlocked});

  final VersionedContent<CourseSummary> catalog;
  final Map<String, bool> unlocked;
}
