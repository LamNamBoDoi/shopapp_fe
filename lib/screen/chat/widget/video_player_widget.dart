import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shopapp_v1/screen/chat/widget/fullscreen_video_player.dart';

class VideoPlayerWidget extends StatefulWidget {
  final String videoUrl;
  final bool isMe;
  final String? thumbnailUrl; // Thumbnail URL

  const VideoPlayerWidget({
    required this.videoUrl,
    required this.isMe,
    this.thumbnailUrl,
    super.key,
  });

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget>
    with AutomaticKeepAliveClientMixin {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isLoading = false; // Trạng thái đang tải khi bấm nút Play
  bool _hasError = false;

  // 1. Chỉ giữ KeepAlive KHI video đã được khởi tạo (đang xem dở)
  @override
  bool get wantKeepAlive => _isInitialized;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  // 2. Hàm này CHỈ CHẠY khi người dùng bấm nút Play
  Future<void> _initializeAndPlay() async {
    if (_isInitialized) {
      _togglePlayPause();
      return;
    }

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      // Cách 1: Stream trực tiếp (Nhanh, mượt, ít tốn dung lượng máy user)
      // _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));

      // Cách 2: Cache file về máy (Tốn dung lượng máy, nhưng xem lại không tốn mạng)
      // Khuyên dùng cách này nếu video ngắn < 1 phút
      final fileInfo =
          await DefaultCacheManager().getSingleFile(widget.videoUrl);
      _controller = VideoPlayerController.file(fileInfo);

      await _controller!.initialize();

      _controller!.addListener(() {
        if (mounted) {
          final isPlaying = _controller!.value.isPlaying;
          if (isPlaying != _isPlaying) {
            setState(() => _isPlaying = isPlaying);
          }
        }
      });

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isLoading = false;
          _isPlaying = true; // Tự động play sau khi load xong
        });
        _controller!.play();
        updateKeepAlive(); // Báo cho Flutter biết là "Giờ hãy giữ widget này sống nhé"
      }
    } catch (e) {
      print("Error loading video: $e");
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
        _isPlaying = false;
      } else {
        _controller!.play();
        _isPlaying = true;
      }
    });
  }

  void _openFullscreen() {
    if (_controller == null || !_isInitialized) return;
    _controller!.pause(); // Pause ở màn hình nhỏ

    Get.to(
      () => FullscreenVideoPlayer(
        videoUrl: widget.videoUrl,
        initialPosition: _controller!.value.position,
        autoPlay: true,
      ),
      transition: Transition.fade,
    )?.then((_) {
      // Khi quay lại từ fullscreen, cập nhật lại trạng thái nếu cần
      if (mounted) _controller!.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Bắt buộc cho KeepAlive

    // Kích thước hiển thị trong khung chat - Giống với ảnh
    final boxConstraints =
        BoxConstraints(maxWidth: Get.size.width * 0.4, maxHeight: 280);

    return Container(
      constraints: boxConstraints,
      child: AspectRatio(
        // Nếu chưa load thì để tỉ lệ mặc định 16:9, load rồi thì theo video
        aspectRatio: _isInitialized ? _controller!.value.aspectRatio : 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // LỚP 1: NỀN VIDEO (Thumbnail hoặc màn hình đen)
              if (!_isInitialized && widget.thumbnailUrl != null)
                // Hiển thị thumbnail khi chưa play
                Image.network(
                  widget.thumbnailUrl!,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: Colors.black87,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white54,
                          strokeWidth: 2,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    print(
                        '❌ [THUMBNAIL] Error loading: ${widget.thumbnailUrl}');
                    print('❌ [THUMBNAIL] Error: $error');
                    // Hiển thị icon lỗi thay vì màn đen
                    return Container(
                      color: Colors.black87,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image_outlined,
                              color: Colors.white54, size: 40),
                          SizedBox(height: 8),
                          Text(
                            'Thumbnail lỗi',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                )
              else if (!_isInitialized)
                // Màn hình đen nếu không có thumbnail
                Container(
                  color: Colors.black87,
                  child: Center(
                    child: Icon(Icons.videocam_outlined,
                        color: Colors.white38, size: 48),
                  ),
                )
              else
                // Video player khi đã initialize
                VideoPlayer(_controller!),

              // LỚP 2: UI (Nút Play / Loading / Error)
              if (_hasError)
                const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red),
                    Text("Lỗi video",
                        style: TextStyle(color: Colors.white, fontSize: 10))
                  ],
                )
              else if (_isLoading)
                const CircularProgressIndicator(color: Colors.white)
              else if (!_isPlaying) // Chỉ hiện nút Play khi đang pause hoặc chưa load
                GestureDetector(
                  onTap: _initializeAndPlay,
                  child: Container(
                    decoration: BoxDecoration(
                        color: Colors.black45,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2)),
                    padding: const EdgeInsets.all(12),
                    child: const Icon(Icons.play_arrow,
                        color: Colors.white, size: 32),
                  ),
                ),

              // LỚP 3: CÁC NÚT ĐIỀU KHIỂN (Chỉ hiện khi đã load xong)
              if (_isInitialized) ...[
                // Nút Fullscreen
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: _openFullscreen,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(4)),
                      child: const Icon(Icons.fullscreen,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ),

                // Thời lượng video
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      _formatDuration(_controller!.value.duration),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),

                // Vùng cảm ứng để Pause/Play khi tap vào video đang chạy
                if (_isPlaying)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _togglePlayPause,
                      child: Container(color: Colors.transparent),
                    ),
                  ),
              ]
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }
}
