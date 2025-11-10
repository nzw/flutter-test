import '../entities/user.dart';

abstract class UserRepository {
  Future<AppUser?> getCurrentUser();
  Future<AppUser> signInWithGoogle();
  Future<void> signOut();
}


