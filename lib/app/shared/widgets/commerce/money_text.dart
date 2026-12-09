import 'package:flutter/material.dart';

import '../../../core/models/money.dart';

class MoneyText extends StatelessWidget {
  const MoneyText(this.money, {super.key, this.style});

  final Money money;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text(
      money.format(),
      style: style ?? Theme.of(context).textTheme.titleMedium,
    );
  }
}
