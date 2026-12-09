import '../../shared/widgets/foundation/ui_v1_widgets.dart';

/// Deduplicate SDK callbacks and rejected Promises from the same operation.
class PodErrorFeedback {
  PodErrorFeedback(this._show, {DateTime Function()? now})
      : _now = now ?? DateTime.now;
  final void Function(String) _show;
  final DateTime Function() _now;
  String? _previous;
  DateTime? _shownAt;

  void reset() {
    _previous = null;
    _shownAt = null;
  }

  void report(String? code, {bool startupFailure = false}) {
    final message = podErrorText(code, startupFailure: startupFailure);
    final time = _now();
    if (_previous == message &&
        _shownAt != null &&
        time.difference(_shownAt!) < const Duration(seconds: 2)) return;
    _previous = message;
    _shownAt = time;
    _show(message);
  }
}

String podErrorText(String? code, {bool startupFailure = false}) =>
    switch (code) {
      'upload' =>
        ui('Could not upload this photo. Please try again.', '图片上传失败，请重试。'),
      'saveUncertain' => ui(
          'The save result could not be confirmed. Reopen the editor before saving again.',
          '无法确认保存结果，请重新打开编辑器后再保存。'),
      'preview' => ui('Could not load this view. Try another product view.',
          '此视图加载失败，请切换其他商品视图。'),
      'unsupportedMedia' =>
        ui('Choose a JPG, PNG or WebP image.', '请选择 JPG、PNG 或 WebP 图片。'),
      'payloadTooLarge' => ui(
          'The file is too large. Photos must be 10 MB or smaller.',
          '文件过大，照片不能超过 10 MB。'),
      'conflict' when startupFailure => ui(
          'This design or specification is unavailable. Reopen the product to continue.',
          '此设计或商品规格已不可用，请重新打开商品后继续。'),
      'conflict' => ui('The design changed. Reopen the editor before saving.',
          '设计状态已变化，请重新打开编辑器后保存。'),
      'unauthorized' => ui(
          'Your session expired. Sign in again to open the designer.',
          '登录已过期，请重新登录后打开编辑器。'),
      'forbidden' => ui(
          'Access to the designer was denied. Please try again later.',
          '编辑器访问被拒绝，请稍后重试。'),
      'notFound' =>
        ui('This design or product template is unavailable.', '此设计或商品模板暂不可用。'),
      'timeout' when startupFailure =>
        ui('The designer took too long to load. Please retry.', '编辑器加载超时，请重试。'),
      'timeout' =>
        ui('This step took too long. Please try again.', '此操作超时，请重试。'),
      'invalidResponse' when startupFailure => ui(
          'The product design setup could not be loaded. Please retry.',
          '无法加载商品设计配置，请重试。'),
      'invalidResponse' => ui(
          'The editor could not process this content. Please try again.',
          '编辑器无法处理此内容，请重试。'),
      'network' => ui(
          'Could not connect to the design service. Check your connection and try again.',
          '无法连接设计服务，请检查网络后重试。'),
      'server' => ui(
          'The design service is temporarily unavailable. Please retry later.',
          '设计服务暂不可用，请稍后重试。'),
      'session' => ui('Your account changed. Reopen this product to continue.',
          '账户状态已变化，请重新打开商品后继续。'),
      _ =>
        ui('Could not complete this step. Please try again.', '暂时无法完成此操作，请重试。'),
    };
