/// Protocols understood by the IR engine.
enum IrProtocol {
  nec('NEC'),
  necExtended('NECext'),
  samsung('Samsung32'),
  sirc('SIRC'),
  sirc15('SIRC15'),
  sirc20('SIRC20'),
  rc5('RC5'),
  rc5x('RC5X'),
  rc6('RC6'),
  kaseikyo('Kaseikyo'),
  mideaAc('MideaAC'),
  raw('RAW');

  const IrProtocol(this.label);

  /// The name used by Flipper's `.ir` format and in diagnostics.
  final String label;
}
