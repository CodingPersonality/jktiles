import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/error_handler.dart';

/// Contract for persisting saved favorite tile IDs.
abstract interface class FavoritesRepository {
  Future<Set<String>> fetchFavoriteIds();
  Future<void> setFavorite(String tileId, {required bool isFavorite});
}

/// In-memory favorites repository used in offline tests / signed-out state.
class LocalFavoritesRepository implements FavoritesRepository {
  final Set<String> _ids = {};

  @override
  Future<Set<String>> fetchFavoriteIds() async => Set.unmodifiable(_ids);

  @override
  Future<void> setFavorite(String tileId, {required bool isFavorite}) async {
    if (isFavorite) {
      _ids.add(tileId);
    } else {
      _ids.remove(tileId);
    }
  }
}

/// Persists favorite tile IDs in Cloud Firestore at `users/{uid}/favorites/{tileId}`.
class FirestoreFavoritesRepository implements FavoritesRepository {
  FirestoreFavoritesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  @override
  Future<Set<String>> fetchFavoriteIds() async {
    final user = _auth.currentUser;
    if (user == null) return const {};

    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('favorites')
          .get();
      return snapshot.docs.map((doc) => doc.id).toSet();
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'FirestoreFavorites.fetchFavoriteIds',
      );
      return const {};
    }
  }

  @override
  Future<void> setFavorite(String tileId, {required bool isFavorite}) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('favorites')
        .doc(tileId);

    try {
      if (isFavorite) {
        await docRef.set({
          'tileId': tileId,
          'savedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await docRef.delete();
      }
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'FirestoreFavorites.setFavorite',
      );
    }
  }
}
