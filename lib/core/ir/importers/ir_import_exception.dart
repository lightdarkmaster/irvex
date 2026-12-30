/// Raised when an imported IR file or code is malformed or unsupported.
class IrImportException implements Exception {
  const IrImportException(this.message, {this.line, this.wordIndex});

  final String message;

  /// 1-based source line, when the source is line-oriented (Flipper `.ir`).
  final int? line;

  /// 0-based word index, when the source is a Pronto hex word list.
  final int? wordIndex;

  @override
  String toString() {
    final location = switch ((line, wordIndex)) {
      (final int line, _) => 'Line $line',
      (_, final int wordIndex) => 'Word $wordIndex',
      _ => null,
    };
    return location == null ? message : '$location: $message';
  }
}
