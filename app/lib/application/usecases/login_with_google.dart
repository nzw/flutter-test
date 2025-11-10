import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';

class LoginWithGoogleUseCase {
  final UserRepository userRepository;
  LoginWithGoogleUseCase(this.userRepository);

  Future<AppUser> execute() {
    return userRepository.signInWithGoogle();
  }
}


