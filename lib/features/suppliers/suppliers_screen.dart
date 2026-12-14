import 'package:flutter/material.dart';

import '../parties/party.dart';
import '../parties/parties_screen.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const PartiesScreen(kind: PartyKind.supplier);
}
