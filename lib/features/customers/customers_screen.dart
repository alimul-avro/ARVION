import 'package:flutter/material.dart';

import '../parties/party.dart';
import '../parties/parties_screen.dart';

class CustomersScreen extends StatelessWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const PartiesScreen(kind: PartyKind.customer);
}
