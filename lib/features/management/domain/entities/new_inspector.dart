import 'package:equatable/equatable.dart';

/// The login to hand to a new inspector. It exists only on the manager's
/// screen: the password is never written to Firestore.
class NewInspector extends Equatable {
  const NewInspector({
    required this.name,
    required this.email,
    required this.password,
  });

  final String name;
  final String email;
  final String password;

  @override
  List<Object?> get props => [name, email, password];

  /// Keeps the password out of logs.
  @override
  String toString() => 'NewInspector($name, $email)';
}
