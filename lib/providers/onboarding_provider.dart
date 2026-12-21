import 'package:flutter/foundation.dart';
import '../services/local_storage_service.dart';

/// Manages first-launch onboarding state.
class OnboardingProvider extends ChangeNotifier {
  OnboardingProvider({LocalStorageService? storageService})
      : _storageService = storageService ?? LocalStorageService();

  final LocalStorageService _storageService;

  bool _isLoaded = false;
  bool _isCompleted = false;

  bool get isLoaded => _isLoaded;
  bool get isCompleted => _isCompleted;

  Future<void> load() async {
    _isCompleted = await _storageService.isOnboardingCompleted();
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _isCompleted = true;
    await _storageService.setOnboardingCompleted(true);
    notifyListeners();
  }
}
