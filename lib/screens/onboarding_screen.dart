import 'package:flutter/material.dart';
import '../widgets/onboarding_page_content.dart';
import 'menu_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;


  void _navigateToMenu() {

    Navigator.pushNamedAndRemoveUntil(context, '/menu', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/background.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  OnboardingPageContent(
                    pageNumber: "1/2",
                    title: "Welcome to Campass",
                    body:
                        "Campass is a digital queuing system that simplifies hallway pass requests. It helps reduce lines and waiting time on campus.",
                    imagePath: 'assets/onboarding1.png',
                    isLastPage: false,
                    onSkip: _navigateToMenu,
                  ),
                  OnboardingPageContent(
                    pageNumber: "2/2",
                    title: "Less Waiting, More Learning",
                    body:
                        "Campass simplifies hallway pass requests for a faster, more organized campus experience.",
                    imagePath: 'assets/onboarding2.png',
                    isLastPage: true,
                    actionButton: _buildGetStartedButton(),
                  ),
                ],
              ),

              
              Positioned(
                bottom: 40,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildDot(isActive: _currentPage == 0),
                    const SizedBox(width: 8),
                    _buildDot(isActive: _currentPage == 1),
                  ],
                ),
              ),

              
              Positioned(
                bottom: 30,
                left: 20,
                right: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _currentPage == 1
                        ? TextButton(
                            onPressed: () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.ease,
                            ),
                            child: const Text(
                              "Prev",
                              style: TextStyle(
                                color: Colors.black45, // Fixed visibility
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : const SizedBox(width: 60),

                    if (_currentPage == 0)
                      TextButton(
                        onPressed: () => _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.ease,
                        ),
                        child: const Text(
                          "Next",
                          style: TextStyle(
                            color: Color(0xFFFF8243),
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 60),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGetStartedButton() {
    return ElevatedButton(
      onPressed: _navigateToMenu, // GET STARTED works here
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFFF8243),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        elevation: 10,
        shadowColor: const Color(0xFFFF8243).withOpacity(0.4),
      ),
      child: const Text(
        "GET STARTED",
        style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
      ),
    );
  }

  Widget _buildDot({required bool isActive}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 6,
      width: isActive ? 20 : 8,
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFF701C1C)
            : Colors.black12, // Visible on white
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }
}
