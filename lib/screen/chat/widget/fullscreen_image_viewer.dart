import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// File: screen/chat/widget/fullscreen_image_viewer.dart
class FullscreenImageViewer extends StatefulWidget {
  final String imageUrl;
  final String? heroTag;

  const FullscreenImageViewer({
    required this.imageUrl,
    this.heroTag,
    super.key,
  });

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformationController =
      TransformationController();

  Animation<Matrix4>? _animationReset;
  AnimationController? _controllerReset;

  bool _showControls = true;
  double _currentScale = 1.0;

  // Để track double tap position
  Offset? _doubleTapPosition;

  @override
  void initState() {
    super.initState();
    _setFullscreen();
    _controllerReset = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    // Listen to scale changes
    _transformationController.addListener(_onTransformChanged);
  }

  void _onTransformChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    if (scale != _currentScale) {
      setState(() {
        _currentScale = scale;
      });
    }
  }

  void _setFullscreen() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    _transformationController.removeListener(_onTransformChanged);
    _transformationController.dispose();
    _controllerReset?.dispose();
    super.dispose();
  }

  // Animate smooth reset to identity
  void _animateResetToIdentity() {
    _animationReset = Matrix4Tween(
      begin: _transformationController.value,
      end: Matrix4.identity(),
    ).animate(
      CurvedAnimation(
        parent: _controllerReset!,
        curve: Curves.easeOut,
      ),
    );

    _animationReset!.addListener(() {
      _transformationController.value = _animationReset!.value;
    });

    _controllerReset!.forward(from: 0);
  }

  // Animate smooth zoom
  void _animateZoomToPosition(Offset position, double targetScale) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();

    if ((currentScale - targetScale).abs() < 0.01) {
      // Already at target scale, reset
      _animateResetToIdentity();
      return;
    }

    // Calculate the position to zoom into
    final renderBox = context.findRenderObject() as RenderBox;
    final tapPosition = renderBox.globalToLocal(position);

    final begin = _transformationController.value;
    final end = Matrix4.identity()
      ..translate(-tapPosition.dx * (targetScale - 1),
          -tapPosition.dy * (targetScale - 1))
      ..scale(targetScale);

    _animationReset = Matrix4Tween(
      begin: begin,
      end: end,
    ).animate(
      CurvedAnimation(
        parent: _controllerReset!,
        curve: Curves.easeOut,
      ),
    );

    _animationReset!.addListener(() {
      _transformationController.value = _animationReset!.value;
    });

    _controllerReset!.forward(from: 0);
  }

  void _handleDoubleTap(TapDownDetails details) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();

    if (currentScale > 1.0) {
      // Already zoomed, reset to original
      _animateResetToIdentity();
    } else {
      // Zoom in to 2x at tap position
      _animateZoomToPosition(details.globalPosition, 2.5);
    }
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });

    // Auto hide controls after 3 seconds
    if (_showControls) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && _showControls) {
          setState(() {
            _showControls = false;
          });
        }
      });
    }
  }

  // Handle scale end to snap back if too small
  void _handleScaleEnd(ScaleEndDetails details) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();

    // If zoomed out too much, animate back to 1x
    if (currentScale < 0.9) {
      _animateResetToIdentity();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        // Single tap to toggle controls
        onTap: _toggleControls,
        // Double tap to zoom
        onDoubleTapDown: (details) => _handleDoubleTap(details),
        child: Stack(
          children: [
            // Image with pinch to zoom
            Center(
              child: InteractiveViewer(
                transformationController: _transformationController,
                minScale: 0.5,
                maxScale: 5.0,
                panEnabled: true,
                scaleEnabled: true,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                onInteractionEnd: _handleScaleEnd,
                child: widget.heroTag != null
                    ? Hero(
                        tag: widget.heroTag!,
                        child: _buildImage(),
                      )
                    : _buildImage(),
              ),
            ),

            // Controls overlay
            if (_showControls) _buildControls(),

            // Scale indicator (bottom right corner)
            if (_currentScale > 1.01)
              Positioned(
                bottom: 80,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${_currentScale.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage() {
    return Image.network(
      widget.imageUrl,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: Colors.white,
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
              ),
              const SizedBox(height: 16),
              Text(
                loadingProgress.expectedTotalBytes != null
                    ? '${(loadingProgress.cumulativeBytesLoaded / 1024).toStringAsFixed(0)} / ${(loadingProgress.expectedTotalBytes! / 1024).toStringAsFixed(0)} KB'
                    : 'Đang tải...',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 60,
              ),
              const SizedBox(height: 16),
              const Text(
                'Không thể tải ảnh',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => Get.back(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Quay lại'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControls() {
    return AnimatedOpacity(
      opacity: _showControls ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 200),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.7),
              Colors.transparent,
              Colors.transparent,
              Colors.black.withOpacity(0.7),
            ],
            stops: const [0.0, 0.15, 0.85, 1.0],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top bar
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close,
                          color: Colors.white, size: 28),
                      onPressed: () => Get.back(),
                    ),
                    const Spacer(),
                    // Zoom out button
                    if (_currentScale > 1.01)
                      IconButton(
                        icon: const Icon(Icons.zoom_out, color: Colors.white),
                        onPressed: _animateResetToIdentity,
                        tooltip: 'Reset zoom',
                      ),
                    // Download button
                    IconButton(
                      icon: const Icon(Icons.download, color: Colors.white),
                      onPressed: () {
                        Get.snackbar(
                          'Download',
                          'Tính năng đang được phát triển',
                          backgroundColor: Colors.black87,
                          colorText: Colors.white,
                          snackPosition: SnackPosition.TOP,
                          margin: const EdgeInsets.all(16),
                          borderRadius: 8,
                          icon: const Icon(Icons.info_outline,
                              color: Colors.white),
                        );
                      },
                    ),
                    // Share button
                    IconButton(
                      icon: const Icon(Icons.share, color: Colors.white),
                      onPressed: () {
                        Get.snackbar(
                          'Share',
                          'Tính năng đang được phát triển',
                          backgroundColor: Colors.black87,
                          colorText: Colors.white,
                          snackPosition: SnackPosition.TOP,
                          margin: const EdgeInsets.all(16),
                          borderRadius: 8,
                          icon: const Icon(Icons.info_outline,
                              color: Colors.white),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Bottom hint
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.touch_app,
                        color: Colors.white70,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Nhấn đúp để zoom',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Icon(
                        Icons.pinch,
                        color: Colors.white70,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Chụm để thu phóng',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
