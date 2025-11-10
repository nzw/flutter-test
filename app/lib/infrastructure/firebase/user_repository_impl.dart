import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:google_sign_in/google_sign_in.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';
import 'firebase_service.dart';

class UserRepositoryImpl implements UserRepository {
  final FirebaseService service;
  UserRepositoryImpl(this.service);

  @override
  Future<AppUser?> getCurrentUser() async {
    final u = service.auth.currentUser;
    if (u == null) return null;
    return AppUser(uid: u.uid, email: u.email, displayName: u.displayName);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    final googleUser = await GoogleSignIn(scopes: ['email', 'profile']).signIn();
    if (googleUser == null) {
      throw Exception('Google sign-in aborted');
    }
    final googleAuth = await googleUser.authentication;
    final credential = fa.GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final cred = await service.auth.signInWithCredential(credential);
    final u = cred.user!;
    return AppUser(uid: u.uid, email: u.email, displayName: u.displayName);
  }

  @override
  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await service.auth.signOut();
  }
}


