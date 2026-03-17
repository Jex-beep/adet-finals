import 'package:flutter/material.dart';

class OnboardingPageContent extends StatefulWidget {
  final String pageNumber, title, body, imagePath;
  final bool isLastPage;
  final Widget? actionButton;
  final VoidCallback? onSkip;

  const OnboardingPageContent({
    super.key,
    required this.pageNumber,
    required this.title,
    required this.body,
    required this.imagePath,
    this.isLastPage = false,
    this.actionButton,
    this.onSkip,
  });

  @override
  State<OnboardingPageContent> createState() => _OnboardingPageContentState();
}

class _OnboardingPageContentState extends State<OnboardingPageContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  // Staggered animations for each element
  late Animation<double> _headerFade;
  late Animation<Offset> _headerSlide;

  late Animation<double> _imageFade;
  late Animation<Offset> _imageSlide;

  late Animation<double> _titleFade;
  late Animation<Offset> _titleSlide;

  late Animation<double> _bodyFade;
  late Animation<Offset> _bodySlide;

  late Animation<double> _buttonFade;
  late Animation<Offset> _buttonSlide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // Helper to build a staggered fade + slide pair
    Animation<double> _fade(double start, double end) => CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOut),
    );

    Animation<Offset> _slide(double start, double end) =>
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: Interval(start, end, curve: Curves.easeOutCubic),
          ),
        );

    // Stagger: header → image → title → body → button
    _headerFade = _fade(0.00, 0.35);
    _headerSlide = _slide(0.00, 0.35);

    _imageFade = _fade(0.15, 0.55);
    _imageSlide = _slide(0.15, 0.55);

    _titleFade = _fade(0.35, 0.70);
    _titleSlide = _slide(0.35, 0.70);

    _bodyFade = _fade(0.50, 0.85);
    _bodySlide = _slide(0.50, 0.85);

    _buttonFade = _fade(0.65, 1.00);
    _buttonSlide = _slide(0.65, 1.00);

    // Play the animation whenever this page appears
    _controller.forward();
  }

  @override
  void didUpdateWidget(OnboardingPageContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-animate if the page content changes (e.g. swiping to next page)
    if (oldWidget.pageNumber != widget.pageNumber) {
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Convenience wrapper
  Widget _animated({
    required Animation<double> fade,
    required Animation<Offset> slide,
    required Widget child,
  }) {
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        children: [
          const SizedBox(height: 20),

          // --- Top Header ---
          _animated(
            fade: _headerFade,
            slide: _headerSlide,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.pageNumber,
                  style: const TextStyle(
                    color: Colors.black26,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (!widget.isLastPage)
                  GestureDetector(
                    onTap: widget.onSkip,
                    child: const Text(
                      "Skip",
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const Spacer(),

          // --- Image Area ---
          _animated(
            fade: _imageFade,
            slide: _imageSlide,
            child: Image.asset(
              widget.imagePath,
              height: 280,
              fit: BoxFit.contain,
            ),
          ),

          const SizedBox(height: 40),

          // --- Title ---
          _animated(
            fade: _titleFade,
            slide: _titleSlide,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1A1A1A),
                letterSpacing: -0.5,
              ),
            ),
          ),

          const SizedBox(height: 15),

          // --- Body ---
          _animated(
            fade: _bodyFade,
            slide: _bodySlide,
            child: Text(
              widget.body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black54,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          // --- Action Button (Get Started) ---
          if (widget.actionButton != null) ...[
            const SizedBox(height: 40),
            _animated(
              fade: _buttonFade,
              slide: _buttonSlide,
              child: widget.actionButton!,
            ),
          ],

          const Spacer(flex: 2),
        ],
      ),
    );
  }
}
