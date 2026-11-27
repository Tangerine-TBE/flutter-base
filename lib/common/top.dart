library;

export 'ext/standard.dart';

/// 統一導出 Riverpod（含 Flutter 綁定）。
///
/// 業務包只需要 import 本文件，不必再聲明 flutter_riverpod 依賴，
/// 版本由 common 統一管理。
export 'package:flutter_riverpod/flutter_riverpod.dart';
