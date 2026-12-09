import 'package:flutter/material.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/ui_v1_state.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../information/information_view.dart';
import '../information/reference_states.dart';

class NotFoundView extends StatelessWidget {
  const NotFoundView({super.key});
  @override
  Widget build(BuildContext context) {
    final state = referenceStates['notFound']!;
    return AppPage(
      topBar: AppTopBar(title: ui('Page not found', '页面不存在'), showBack: true),
      child: SingleChildScrollView(
        child: UiV1State(
          symbol: state[0],
          title: state[1],
          message: state[2],
          eyebrow: '404 · PRINTINE',
          actionLabel: state[4],
          action: () => openUiPage('shop'),
          onHelp: () => openUiPage('help'),
        ),
      ),
    );
  }
}
