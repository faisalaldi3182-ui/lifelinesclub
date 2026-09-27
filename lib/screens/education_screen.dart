import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../core/home_layout.dart';
import '../models/course_video.dart';

class EducationScreen extends StatefulWidget {
  /// `true` عند عرضها كتبويب داخل الشاشة الرئيسية: بدون AppBar خاص، ويبدأ
  /// المحتوى أسفل الهيدر الرئيسي. `false` كصفحة مستقلة.
  final bool isHomeTab;

  const EducationScreen({super.key, this.isHomeTab = false});

  @override
  State<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends State<EducationScreen> {
  static const String _kAllCategory = 'all';

  String _searchQuery = '';
  String _selectedCategory = _kAllCategory;

  late final Stream<QuerySnapshot> _videosStream = FirebaseFirestore.instance
      .collection('education_videos')
      .snapshots();

  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      // كتبويب في الرئيسية: الهيدر الرئيسي يحل محل الـ AppBar
      appBar: widget.isHomeTab
          ? null
          : AppBar(
              title: Text(
                'education.title'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                  color: Colors.white,
                ),
              ),
              backgroundColor: bgDark,
              elevation: 0,
              centerTitle: false,
              automaticallyImplyLeading: false,
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              widget.isHomeTab ? homeTabContentTop(context) : 10,
              20,
              16,
            ),
            child: SizedBox(
              height: 50,
              child: TextField(
                style: const TextStyle(color: Colors.white),
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'education.searchHint'.tr(),
                  hintStyle: TextStyle(color: textDim, fontSize: 14),
                  prefixIcon: Icon(Icons.search, color: textDim),
                  filled: true,
                  fillColor: cardDark,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _videosStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'education.fetchError'.tr(),
                      style: TextStyle(color: neonYellow),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: neonYellow),
                  );
                }

                final String languageCode = context.locale.languageCode;
                final docs = snapshot.data?.docs ?? [];
                final List<CourseVideo> allCourses = docs.map((doc) {
                  return CourseVideo.fromFirestore(
                    doc.id,
                    doc.data() as Map<String, dynamic>,
                  );
                }).toList();

                final Set<String> categoriesSet = {_kAllCategory};
                for (final course in allCourses) {
                  final String category = course.category(languageCode);
                  if (category.isNotEmpty) categoriesSet.add(category);
                }

                final categories = categoriesSet.toList();
                final effectiveCategory = categories.contains(_selectedCategory)
                    ? _selectedCategory
                    : _kAllCategory;

                final filteredCourses = allCourses.where((course) {
                  final String category = course.category(languageCode);
                  final String title = course.title(languageCode);
                  final String description = course.description(languageCode);
                  final matchesCategory =
                      effectiveCategory == _kAllCategory ||
                      category == effectiveCategory;
                  final matchesSearch =
                      title.toLowerCase().contains(
                        _searchQuery.toLowerCase(),
                      ) ||
                      description.toLowerCase().contains(
                        _searchQuery.toLowerCase(),
                      );
                  return matchesCategory && matchesSearch;
                }).toList();

                return Column(
                  children: [
                    SizedBox(
                      height: 40,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: categories.length,
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final isSelected = category == effectiveCategory;
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedCategory = category),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? neonYellow
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Text(
                                    category == _kAllCategory
                                        ? 'education.categoryAll'.tr()
                                        : category,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.black
                                          : textDim,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: filteredCourses.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.video_library_outlined,
                                    size: 60,
                                    color: textDim,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'education.emptyState'.tr(),
                                    style: TextStyle(
                                      color: textDim,
                                      fontSize: 14,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: GridView.builder(
                                physics: const BouncingScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 16,
                                      mainAxisSpacing: 16,
                                      childAspectRatio: 0.75,
                                    ),
                                itemCount: filteredCourses.length,
                                itemBuilder: (context, index) {
                                  final course = filteredCourses[index];
                                  final videoId =
                                      YoutubePlayerController.convertUrlToId(
                                        course.videoUrl,
                                      ) ??
                                      '';
                                  final thumbnailUrl =
                                      YoutubePlayerController.getThumbnail(
                                        videoId: videoId,
                                      );

                                  return GestureDetector(
                                    onTap: () =>
                                        _showCourseDetails(context, course),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: cardDark,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.05,
                                          ),
                                          width: 1,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Container(
                                                height: 110,
                                                width: double.infinity,
                                                decoration: BoxDecoration(
                                                  color: Colors.black,
                                                  borderRadius:
                                                      const BorderRadius.vertical(
                                                        top: Radius.circular(
                                                          20,
                                                        ),
                                                      ),
                                                  image: videoId.isNotEmpty
                                                      ? DecorationImage(
                                                          image: NetworkImage(
                                                            thumbnailUrl,
                                                          ),
                                                          fit: BoxFit.cover,
                                                          colorFilter:
                                                              ColorFilter.mode(
                                                                Colors.black
                                                                    .withValues(
                                                                      alpha:
                                                                          0.2,
                                                                    ),
                                                                BlendMode
                                                                    .darken,
                                                              ),
                                                        )
                                                      : null,
                                                ),
                                                child: videoId.isEmpty
                                                    ? Icon(
                                                        Icons.video_library,
                                                        color: textDim,
                                                        size: 40,
                                                      )
                                                    : null,
                                              ),
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: neonYellow.withValues(
                                                    alpha: 0.9,
                                                  ),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.play_arrow_rounded,
                                                  color: Colors.black,
                                                  size: 24,
                                                ),
                                              ),
                                              Positioned(
                                                top: 8,
                                                right: 8,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withValues(alpha: 0.7),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    course.category(
                                                      languageCode,
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 9,
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding: const EdgeInsets.all(
                                                12.0,
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    course.title(languageCode),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 12,
                                                      color: Colors.white,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                  Text(
                                                    course.duration,
                                                    style: TextStyle(
                                                      color: textDim,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                    const SizedBox(height: 100), // مسافة تحت عشان المنيو العائم
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showCourseDetails(BuildContext context, CourseVideo course) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return CourseDetailsSheet(course: course);
      },
    );
  }
}

class CourseDetailsSheet extends StatefulWidget {
  final CourseVideo course;
  const CourseDetailsSheet({super.key, required this.course});

  @override
  State<CourseDetailsSheet> createState() => _CourseDetailsSheetState();
}

class _CourseDetailsSheetState extends State<CourseDetailsSheet> {
  late YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    final videoId =
        YoutubePlayerController.convertUrlToId(widget.course.videoUrl) ??
        'Pj7nZ1-6BQA';

    _controller = YoutubePlayerController.fromVideoId(
      videoId: videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(mute: false, enableCaption: true),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: YoutubePlayer(controller: _controller),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFD8FA00).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  widget.course.category(context.locale.languageCode),
                  style: const TextStyle(
                    color: Color(0xFFD8FA00),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.course.title(context.locale.languageCode),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: Color(0xFF8E8E93),
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.course.duration,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'education.contentDetails'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.course.description(context.locale.languageCode),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
