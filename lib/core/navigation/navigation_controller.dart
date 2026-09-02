import 'package:flutter/foundation.dart';

class NavigationController extends ChangeNotifier {
  int _index;

  NavigationController({int initialIndex = 0}) : _index = initialIndex;

  int get index => _index;

  void setIndex(int newIndex) {
    if (newIndex == _index) return;
    _index = newIndex;
    notifyListeners();
  }
}
