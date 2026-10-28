import 'package:eClassify/ui/screens/widgets/location_map/location_map_controller.dart';
import 'package:eClassify/ui/screens/widgets/location_map/location_map_widget.dart';
import 'package:flutter/material.dart';

class GoogleMapScreen extends StatelessWidget {
  const GoogleMapScreen({super.key, required this.controller});

  final LocationMapController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: LocationMapWidget(
                controller: controller,
                showMyLocationButton: false,
                interactive: false,
                showMarker: false,
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                elevation: 3,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: "Back",
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
