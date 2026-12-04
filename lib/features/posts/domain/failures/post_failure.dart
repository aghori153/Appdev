class PostFailure implements Exception {
  const PostFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class AlreadyClaimedFailure extends PostFailure {
  const AlreadyClaimedFailure()
      : super('Someone has already claimed this item.');
}

class OwnPostClaimFailure extends PostFailure {
  const OwnPostClaimFailure() : super('You cannot claim your own post.');
}
