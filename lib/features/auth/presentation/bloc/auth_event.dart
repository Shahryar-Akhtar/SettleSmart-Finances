part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class AuthStateChanged extends AuthEvent {
  final AppUser? user;
  const AuthStateChanged(this.user);

  @override
  List<Object?> get props => [user];
}

class SignInWithEmailRequested extends AuthEvent {
  final String email;
  final String password;

  const SignInWithEmailRequested(this.email, this.password);

  @override
  List<Object?> get props => [email, password];
}

class SignInWithGoogleRequested extends AuthEvent {
  const SignInWithGoogleRequested();
}

class SignInWithAppleRequested extends AuthEvent {
  const SignInWithAppleRequested();
}

class SignUpRequested extends AuthEvent {
  final String name;
  final String email;
  final String password;

  const SignUpRequested(this.name, this.email, this.password);

  @override
  List<Object?> get props => [name, email, password];
}

class SignOutRequested extends AuthEvent {
  const SignOutRequested();
}

class ResetPasswordRequested extends AuthEvent {
  final String email;
  const ResetPasswordRequested(this.email);

  @override
  List<Object?> get props => [email];
}

class DeleteAccountRequested extends AuthEvent {
  const DeleteAccountRequested();
}


class UpdateProfileRequested extends AuthEvent {
  final String? displayName;
  final String? username;
  final dynamic photoFile;

  const UpdateProfileRequested({
    this.displayName,
    this.username,
    this.photoFile,
  });

  @override
  List<Object?> get props => [displayName, username, photoFile];
}
