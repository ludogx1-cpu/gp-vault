import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UserProvider extends ChangeNotifier {
  /// True once the signed-in player has bought "Golden Paw Ad-Free".
  /// Set only by the backend after a verified Stripe payment (users can't
  /// write `adFree` themselves; see firestore.rules).
  static final ValueNotifier<bool> adFree = ValueNotifier<bool>(false);

  Map<String, dynamic>? _userData;
  StreamSubscription<DocumentSnapshot>? _userSubscription;

  Map<String, dynamic>? get userData => _userData;
  bool get isAdFree => adFree.value;

  UserProvider() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null) {
        _listenToUserDoc(user.uid);
      } else {
        _userSubscription?.cancel();
        _userData = null;
        adFree.value = false;
        notifyListeners();
      }
    });
  }

  void _listenToUserDoc(String uid) {
    _userSubscription?.cancel();
    _userSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        _userData = snapshot.data();
        adFree.value = _userData?['adFree'] == true;
        notifyListeners();
      }
    }, onError: (e) {
      debugPrint("User listener error: $e");
    });
  }

  @override
  void dispose() {
    _userSubscription?.cancel();
    super.dispose();
  }
}
