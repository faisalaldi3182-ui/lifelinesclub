import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../models/course_video.dart';

/// معرّف يوتيوب من رابط الدرس، أو `null` إن لم يكن الرابط من يوتيوب
/// (رابط مباشر لملف فيديو أو فيديو مرفوع على Firebase Storage).
String? youtubeIdOf(String url) {
  final id = YoutubePlayerController.convertUrlToId(url.trim());
  return (id == null || id.isEmpty) ? null : id;
}

final _drivePathId = RegExp(r'/file/d/([A-Za-z0-9_-]+)');

/// معرّف ملف جوجل درايف من الرابط، أو `null` إن لم يكن رابط درايف.
String? googleDriveFileId(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  if (host != 'drive.google.com' && host != 'docs.google.com') return null;

  final fromPath = _drivePathId.firstMatch(uri.path)?.group(1);
  if (fromPath != null) return fromPath;
  final fromQuery = uri.queryParameters['id'];
  return (fromQuery == null || fromQuery.isEmpty) ? null : fromQuery;
}

/// رابط يقدر مشغّل الفيديو يقرأه: رابط مشاركة درايف (صفحة HTML وليس ملف
/// فيديو) يتحوّل لرابط التحميل المباشر للملف، وأي رابط آخر يرجع كما هو.
String playableVideoUrl(String url) {
  final driveId = googleDriveFileId(url);
  if (driveId == null) return url.trim();
  return 'https://drive.google.com/uc?export=download&id=$driveId';
}

/// صورة الفيديو المصغّرة: الصورة المحفوظة من لوحة الأدمن إن وُجدت، وإلا
/// صورة يوتيوب أو درايف، وإلا `null` ويعرض المستدعي أيقونة بديلة.
String? courseThumbnailUrl(CourseVideo course) {
  if (course.thumbnailUrl.isNotEmpty) return course.thumbnailUrl;
  final youtubeId = youtubeIdOf(course.videoUrl);
  if (youtubeId != null) {
    return YoutubePlayerController.getThumbnail(videoId: youtubeId);
  }
  final driveId = googleDriveFileId(course.videoUrl);
  if (driveId != null) {
    return 'https://drive.google.com/thumbnail?id=$driveId&sz=w640';
  }
  return null;
}

/// مشغّل فيديو الأكاديمية: يستخدم مشغّل يوتيوب لروابط يوتيوب، ومشغّل
/// الفيديو العادي لأي رابط آخر (mp4 / m3u8 / Firebase Storage / جوجل درايف...).
class CourseVideoPlayer extends StatelessWidget {
  const CourseVideoPlayer({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final youtubeId = youtubeIdOf(url);
    if (youtubeId != null) return _YoutubeCoursePlayer(videoId: youtubeId);
    return _DirectCoursePlayer(url: playableVideoUrl(url));
  }
}

class _YoutubeCoursePlayer extends StatefulWidget {
  const _YoutubeCoursePlayer({required this.videoId});

  final String videoId;

  @override
  State<_YoutubeCoursePlayer> createState() => _YoutubeCoursePlayerState();
}

class _YoutubeCoursePlayerState extends State<_YoutubeCoursePlayer> {
  late final YoutubePlayerController _controller =
      YoutubePlayerController.fromVideoId(
        videoId: widget.videoId,
        autoPlay: false,
        params: const YoutubePlayerParams(mute: false, enableCaption: true),
      );

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return YoutubePlayer(controller: _controller);
  }
}

class _DirectCoursePlayer extends StatefulWidget {
  const _DirectCoursePlayer({required this.url});

  final String url;

  @override
  State<_DirectCoursePlayer> createState() => _DirectCoursePlayerState();
}

class _DirectCoursePlayerState extends State<_DirectCoursePlayer> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null || !uri.hasScheme) {
      setState(() => _hasError = true);
      return;
    }

    final videoController = VideoPlayerController.networkUrl(uri);
    _videoController = videoController;
    try {
      await videoController.initialize();
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
      return;
    }
    if (!mounted) return;

    setState(() {
      _chewieController = ChewieController(
        videoPlayerController: videoController,
        autoPlay: false,
        aspectRatio: videoController.value.aspectRatio,
        materialProgressColors: ChewieProgressColors(
          playedColor: const Color(0xFFD8FA00),
          handleColor: const Color(0xFFD8FA00),
          bufferedColor: Colors.white24,
          backgroundColor: Colors.white12,
        ),
      );
    });
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chewieController = _chewieController;

    return AspectRatio(
      aspectRatio: chewieController?.aspectRatio ?? 16 / 9,
      child: Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: _hasError
            ? const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFF8E8E93),
                size: 40,
              )
            : chewieController == null
            ? const CircularProgressIndicator(color: Color(0xFFD8FA00))
            : Chewie(controller: chewieController),
      ),
    );
  }
}
