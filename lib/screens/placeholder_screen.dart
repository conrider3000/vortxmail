import 'package:flutter/material.dart';

class PlaceholderScreen extends StatelessWidget {
  final String featureName;
  const PlaceholderScreen({super.key, required this.featureName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(featureName)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction, size: 64, color: Colors.amber),
            const SizedBox(height: 20),
            Text("Opa! A funcionalidade '$featureName' ainda está sendo desenvolvida.", 
                 textAlign: TextAlign.center),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Voltar"),
            )
          ],
        ),
      ),
    );
  }
}