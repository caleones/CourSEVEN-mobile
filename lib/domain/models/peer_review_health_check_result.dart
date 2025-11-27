class PeerReviewHealthCheckResult {
  final bool isValid;
  final String message;

  const PeerReviewHealthCheckResult({
    required this.isValid,
    required this.message,
  });
}