// Reacts to one execution through its MutationResult and callbacks, with
// errors mapped by configureMutations.
//
// Run: dart run example/execution_result_example.dart

import 'package:mutations/mutations.dart';

Future<void> main() async {
  configureMutations(
    errorInfoMapper: (Object error, StackTrace stackTrace) {
      if (error is AuthException) {
        return const ErrorInfo(
          message: 'Wrong email or password.',
          code: 'authentication_failed',
        );
      }

      return const ErrorInfo(message: 'Something went wrong.');
    },
  );

  final Mutation<String> signIn = Mutation<String>();

  await signInAs(signIn, 'ada@example.com');
  await signInAs(signIn, 'unknown@example.com');

  signIn.dispose();
}

Future<void> signInAs(Mutation<String> signIn, String email) async {
  final MutationResult<String> result = await signIn.run(
    () => authenticate(email),
    onSuccess: (String user) => print('Session saved for $user'),
    onError: (Object error, StackTrace stackTrace) => print('Logged: $error'),
  );

  result.when(
    succeeded: (String user) => print('Open the home screen for $user'),
    errored: (ErrorInfo errorInfo, Object error, StackTrace stackTrace) =>
        print('Show "${errorInfo.message}" (${errorInfo.code})'),
    ignored: (MutationIgnoreReason reason) {},
  );
}

final class AuthException implements Exception {
  const AuthException(this.email);

  final String email;

  @override
  String toString() => 'AuthException: no account for $email';
}

/// Simulates a network request.
Future<String> authenticate(String email) async {
  await Future<void>.delayed(const Duration(milliseconds: 100));

  if (email != 'ada@example.com') throw AuthException(email);

  return 'Ada';
}

// Output:
// Session saved for Ada
// Open the home screen for Ada
// Logged: AuthException: no account for unknown@example.com
// Show "Wrong email or password." (authentication_failed)
